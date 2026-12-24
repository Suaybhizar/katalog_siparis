import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/network/api_error.dart';
import 'package:katalog_siparis/features/imports/application/import_providers.dart';
import 'package:katalog_siparis/features/imports/data/api_import_repository.dart';
import 'package:katalog_siparis/features/imports/data/fake_import_repository.dart';
import 'package:katalog_siparis/features/imports/domain/import_job.dart';

import '../../helpers/auth_overrides.dart';

ExcelFile _file({String name = 'liste.xlsx', List<int>? bytes, int? size}) {
  final data = Uint8List.fromList(bytes ?? [0x50, 0x4B, 3, 4, 9]);
  return ExcelFile(name: name, size: size ?? data.length, bytes: data);
}

const _job = {
  'id': 7,
  'fileName': 'liste.xlsx',
  'type': 'Price',
  'status': 'CompletedWithErrors',
  'totalRows': 3,
  'successRows': 2,
  'rejectedRows': 1,
  'createdAt': '2026-12-24T21:30:00Z',
  'added': 1,
  'updated': 1,
  'restored': 0,
  'priceListId': 2,
  'priceListName': 'Bayi',
  'rejected': [
    {
      'row': 4,
      'values': ['123', null],
      'errors': [
        {'column': null, 'message': 'Hata'}
      ],
    }
  ],
};

class _Server implements HttpClientAdapter {
  _Server({this.status = 200, this.reply = _job});

  final int status;
  final Object reply;
  final requests = <RequestOptions>[];
  String body = '';

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    if (requestStream != null) {
      body = latin1.decode(await requestStream.expand((c) => c).toList());
    }
    return ResponseBody.fromString(jsonEncode(reply), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType]
    });
  }

  @override
  void close({bool force = false}) {}
}

ApiImportRepository _api(_Server server) => ApiImportRepository(Dio(BaseOptions(
      baseUrl: 'https://api.test',
      receiveTimeout: const Duration(seconds: 15),
    ))
      ..httpClientAdapter = server);

class _ScriptedRepository extends FakeImportRepository {
  _ScriptedRepository(this.answer);

  final Future<ImportJob> Function() answer;
  int calls = 0;

  @override
  Future<ImportJob> importProducts(ExcelFile file) {
    calls++;
    return answer();
  }
}

DioException _lost(String path, DioExceptionType type) =>
    DioException(requestOptions: RequestOptions(path: path), type: type);

void main() {
  group('ExcelFile', () {
    test('uzanti, imza ve boyut denetlenir', () {
      expect(_file().validate(), isNull);
      expect(_file(name: 'LISTE.XLSX').validate(), isNull);
      expect(_file(name: 'liste.xls').validate(), contains('.xlsx'));
      expect(_file(bytes: [1, 2, 3, 4]).validate(), contains('.xlsx'));
      expect(_file(bytes: []).validate(), contains('seçilmelidir'));
      expect(_file(size: ExcelFile.maxBytes).validate(), isNull);
      expect(_file(size: ExcelFile.maxBytes + 1).validate(), contains('5 MB'));
    });
  });

  group('API', () {
    test('fiyat aktarimi: tur, liste, icerik turu ve uzun bekleme suresi',
        () async {
      final server = _Server();
      final job = await _api(server).importPrices(_file(), priceListId: 2);

      expect(
          server.requests.map((r) => r.path), ['/auth/me', '/imports/prices']);
      expect(server.requests.last.receiveTimeout,
          ApiImportRepository.processingTimeout);
      expect(server.body, contains('name="priceListId"'));
      expect(server.body, contains('filename="liste.xlsx"'));
      expect(server.body.toLowerCase(),
          contains('content-type: ${ExcelFile.mimeType}'));

      expect(job.type, ImportType.price);
      expect(job.status, ImportStatus.completedWithErrors);
      expect(job.createdAt, DateTime.utc(2026, 12, 24, 21, 30));
      expect(job.rejected.single.values, ['123', '']);
      expect(job.rejected.single.errors.single.column, isNull);
    });

    test('gecersiz dosya hic gonderilmez', () async {
      final server = _Server();
      await expectLater(_api(server).importProducts(_file(name: 'a.csv')),
          throwsA(isA<DioException>()));
      expect(server.requests, isEmpty);
    });

    test('indirmede bayt gelen hata mesaji okunur', () async {
      final server =
          _Server(status: 404, reply: {'title': 'Aktarım bulunamadı.'});
      try {
        await _api(server).downloadErrors(9);
        fail('404 beklenirdi');
      } catch (e) {
        expect(apiErrorMessage(e), 'Aktarım bulunamadı.');
      }
      expect(server.requests.single.path, '/imports/9/errors.xlsx');
    });
  });

  group('yukleme durumu', () {
    ProviderContainer container(FakeImportRepository repo) {
      final c = ProviderContainer(overrides: [
        ...signedOut(),
        importRepositoryProvider.overrideWithValue(repo),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    test('surerken ikinci yukleme gonderilmez', () async {
      final gate = Completer<ImportJob>();
      final repo = _ScriptedRepository(() => gate.future);
      final c = container(repo);
      final notifier = c.read(importUploadProvider.notifier);

      final first = notifier.upload(_file());
      expect(c.read(importUploadProvider).running, isTrue);
      expect(await notifier.upload(_file()), isNull);
      expect(repo.calls, 1);

      gate.complete(await FakeImportRepository().importProducts(_file()));
      expect(await first, isNotNull);
      expect(c.read(importUploadProvider).running, isFalse);
    });

    test('yanit beklerken kopan baglantida sonuc belirsiz denir', () async {
      final c = container(_ScriptedRepository(() async =>
          throw _lost('/imports/products', DioExceptionType.receiveTimeout)));
      await c.read(importUploadProvider.notifier).upload(_file());
      final state = c.read(importUploadProvider);
      expect(state.error, ImportUploadController.unknownResultMessage);
      expect(state.fileRejected, isFalse);
    });

    test('dosya gonderilmeden kopan baglantida yalnizca baglanti hatasi',
        () async {
      final c = container(_ScriptedRepository(() async =>
          throw _lost('/auth/me', DioExceptionType.connectionError)));
      await c.read(importUploadProvider.notifier).upload(_file());
      expect(c.read(importUploadProvider).error,
          contains('Sunucuya bağlanılamadı'));
    });

    test('gecersiz dosyada fileRejected', () async {
      final c = container(FakeImportRepository());
      await c.read(importUploadProvider.notifier).upload(_file(name: 'a.csv'));
      expect(c.read(importUploadProvider).fileRejected, isTrue);
    });
  });
}
