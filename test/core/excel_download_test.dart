import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/excel/excel_download_button.dart';
import 'package:katalog_siparis/core/excel/excel_transfer.dart';
import 'package:katalog_siparis/core/network/api_client.dart';
import 'package:katalog_siparis/core/network/api_error.dart';
import 'package:katalog_siparis/core/network/fake_problem.dart';
import 'package:material_ui/material_ui.dart';

/// Tek yanıt döner ve isteği saklar.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.status, this.body);

  final int status;
  final List<int> body;
  RequestOptions? request;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    request = options;
    return ResponseBody.fromBytes(body, status);
  }

  @override
  void close({bool force = false}) {}
}

Future<List<String>> _pumpButton(
  WidgetTester tester,
  Future<Uint8List?> Function() download, {
  Future<bool> Function(String, Uint8List)? save,
}) async {
  final saved = <String>[];
  await tester.pumpWidget(ProviderScope(
    overrides: [
      excelSaverProvider.overrideWithValue(save ??
          (name, bytes) async {
            saved.add('$name:${bytes.length}');
            return true;
          }),
    ],
    child: MaterialApp(
      home: Scaffold(
        appBar: AppBar(actions: [
          ExcelDownloadButton.icon(fileName: 'a.xlsx', download: download),
        ]),
      ),
    ),
  ));
  return saved;
}

void main() {
  (Dio, _Adapter) dioWith(int status, List<int> body) {
    final adapter = _Adapter(status, body);
    final dio = Dio(BaseOptions(baseUrl: 'https://test.local/api/v1'))
      ..httpClientAdapter = adapter;
    return (dio, adapter);
  }

  test('indirme dogru adrese gider ve baytlari dondurur', () async {
    final (dio, adapter) = dioWith(200, [1, 2, 3]);
    final container = ProviderContainer(
      overrides: [dioProvider.overrideWithValue(dio)],
    );
    addTearDown(container.dispose);

    final bytes = await downloadExcel(dio, '/exports/orders.xlsx',
        query: {'from': '2026-12-01'});

    expect(bytes, [1, 2, 3]);
    expect(adapter.request!.uri.toString(),
        'https://test.local/api/v1/exports/orders.xlsx?from=2026-12-01');
  });

  test('bayt gelen ProblemDetails mesaji okunur', () async {
    final (dio, _) = dioWith(
        409, utf8.encode(jsonEncode({'title': 'Tarih aralığını daraltın.'})));
    Object? error;
    try {
      await downloadExcel(dio, '/exports/orders.xlsx');
    } catch (e) {
      error = e;
    }
    expect(apiErrorMessage(error!), 'Tarih aralığını daraltın.');
  });

  testWidgets('indirirken dugme kilitli, bitince dosya kaydedilir',
      (tester) async {
    final gate = Completer<Uint8List?>();
    var calls = 0;
    final saved = await _pumpButton(tester, () {
      calls++;
      return gate.future;
    });

    await tester.tap(find.byTooltip('Excel indir'));
    await tester.pump();
    expect(
        tester.widget<IconButton>(find.byType(IconButton)).onPressed, isNull);
    await tester.tap(find.byType(IconButton), warnIfMissed: false);
    gate.complete(Uint8List(4));
    await tester.pumpAndSettle();

    expect(calls, 1);
    expect(saved, ['a.xlsx:4']);
    expect(find.text('a.xlsx kaydedildi.'), findsOneWidget);
    expect(tester.widget<IconButton>(find.byType(IconButton)).onPressed,
        isNotNull);
  });

  testWidgets('vazgecilirse dosya kaydedilmez, mesaj cikmaz', (tester) async {
    final saved = await _pumpButton(tester, () async => null);
    await tester.tap(find.byTooltip('Excel indir'));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('sunucu hatasi ve kaydetme hatasi ayri gosterilir',
      (tester) async {
    await _pumpButton(tester, () async => throw fakeProblem(409, 'Çok fazla'));
    await tester.tap(find.byTooltip('Excel indir'));
    await tester.pumpAndSettle();
    expect(find.text('Çok fazla'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _pumpButton(tester, () async => Uint8List(1),
        save: (_, __) async => throw Exception('disk'));
    await tester.tap(find.byTooltip('Excel indir'));
    await tester.pumpAndSettle();
    expect(find.text('Dosya kaydedilemedi, tekrar deneyin.'), findsOneWidget);
  });
}
