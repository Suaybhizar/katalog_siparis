import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/network/auth_interceptor.dart';

/// Yalnizca gecerli token'la 200, aksi halde 401 donen sahte sunucu.
class _FakeServer implements HttpClientAdapter {
  String validToken = 'yeni';
  final seenAuth = <Object?>[];
  final seenBodies = <List<int>>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    seenAuth.add(options.headers['Authorization']);
    if (requestStream != null) {
      seenBodies.add(await requestStream.expand((chunk) => chunk).toList());
    }
    final ok = options.headers['Authorization'] == 'Bearer $validToken';
    return ResponseBody.fromString(
      ok ? '{"ok":true}' : '{"title":"Oturum açmanız gerekiyor."}',
      ok ? 200 : 401,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType]
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _FakeServer server;
  late Dio dio;
  String? accessToken;
  late int refreshCalls;
  late Future<String?> Function() onRefresh;

  setUp(() {
    server = _FakeServer();
    accessToken = 'eski';
    refreshCalls = 0;
    onRefresh = () async {
      accessToken = server.validToken;
      return accessToken;
    };
    dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = server;
    dio.interceptors.add(AuthInterceptor(
      dio: dio,
      readAccessToken: () async => accessToken,
      refreshAccessToken: () async {
        refreshCalls++;
        // Gercek yenileme gibi kisa bir bekleme: esszamanli 401'ler sirada beklesin.
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return onRefresh();
      },
    ));
  });

  test('gecerli token istege eklenir, yenileme yapilmaz', () async {
    accessToken = 'yeni';

    final response = await dio.get<Map<String, dynamic>>('/orders');

    expect(response.statusCode, 200);
    expect(server.seenAuth, ['Bearer yeni']);
    expect(refreshCalls, 0);
  });

  test('401 gelince token yenilenir ve istek bir kez tekrarlanir', () async {
    final response = await dio.get<Map<String, dynamic>>('/orders');

    expect(response.statusCode, 200);
    expect(server.seenAuth, ['Bearer eski', 'Bearer yeni']);
    expect(refreshCalls, 1);
  });

  test('401 sonrasi dosya yuklemesi ayni govdeyle tekrarlanir', () async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes([1, 2, 3], filename: 'a.jpg'),
    });

    final response =
        await dio.put<Map<String, dynamic>>('/products/1/image', data: form);

    expect(response.statusCode, 200);
    expect(server.seenBodies, hasLength(2));
    expect(server.seenBodies.last, server.seenBodies.first);
  });

  test('ayni anda gelen iki 401 tek yenileme yapar', () async {
    final responses = await Future.wait([
      dio.get<Map<String, dynamic>>('/orders'),
      dio.get<Map<String, dynamic>>('/products'),
    ]);

    expect(responses.map((r) => r.statusCode), [200, 200]);
    expect(refreshCalls, 1);
  });

  test('yenileme basarisizsa ilk 401 hatasi doner', () async {
    onRefresh = () async => null;

    await expectLater(
      dio.get<void>('/orders'),
      throwsA(isA<DioException>()
          .having((e) => e.response?.statusCode, 'status', 401)),
    );
    expect(refreshCalls, 1);
  });

  test('tekrar deneme de 401 alirsa sonsuz donguye girmez', () async {
    onRefresh = () async => accessToken = 'hala-gecersiz';

    await expectLater(dio.get<void>('/orders'), throwsA(isA<DioException>()));
    expect(refreshCalls, 1);
    expect(server.seenAuth, ['Bearer eski', 'Bearer hala-gecersiz']);
  });

  test('token yoksa baslik eklenmez', () async {
    accessToken = null;
    onRefresh = () async => null;

    await expectLater(dio.get<void>('/orders'), throwsA(isA<DioException>()));
    expect(server.seenAuth, [null]);
  });
}
