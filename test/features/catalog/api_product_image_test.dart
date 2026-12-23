import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/network/api_error.dart';
import 'package:katalog_siparis/core/network/auth_interceptor.dart';
import 'package:katalog_siparis/features/catalog/data/api_product_repository.dart';

/// Gecerli token'i 'yeni' olan sahte sunucu; her istegi ve govdesini kaydeder.
class _CapturingServer implements HttpClientAdapter {
  final requests = <String>[];
  late RequestOptions request;
  late String body;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final auth = options.headers['Authorization'];
    requests.add('${options.method} ${options.path} ${auth ?? '-'}');
    request = options;
    body = requestStream == null
        ? ''
        : latin1.decode(await requestStream.expand((chunk) => chunk).toList());
    final expired = auth == 'Bearer eski';
    return ResponseBody.fromString(
      expired
          ? '{"title":"Oturum açmanız gerekiyor."}'
          : '{"imageUrl":"https://api.test/images/products/1.png?v=5"}',
      expired ? 401 : 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType]
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

/// Uygulamadaki gibi AuthInterceptor'li istemci.
Dio _authorizedDio(
  _CapturingServer server, {
  required Future<String?> Function() refresh,
}) {
  var token = 'eski';
  final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
    ..httpClientAdapter = server;
  dio.interceptors.add(AuthInterceptor(
    dio: dio,
    readAccessToken: () async => token,
    refreshAccessToken: () async {
      final next = await refresh();
      if (next != null) token = next;
      return next;
    },
  ));
  return dio;
}

void main() {
  test('gorsel file alaninda, icerikten algilanan turle PUT edilir', () async {
    final server = _CapturingServer();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = server;
    final bytes = Uint8List.fromList([..._pngSignature, 1, 2]);

    final url = await ApiProductRepository(dio).uploadImage('86 9/1', bytes);

    expect(url, 'https://api.test/images/products/1.png?v=5');
    expect(server.request.method, 'PUT');
    expect(server.request.path, '/products/86%209%2F1/image');
    expect(server.request.sendTimeout, const Duration(seconds: 60));
    expect(server.request.receiveTimeout, const Duration(seconds: 60));
    expect(server.body, contains('name="file"; filename="86 9/1.png"'));
    expect(server.body.toLowerCase(), contains('content-type: image/png'));
    expect(server.body, contains(latin1.decode(bytes)));
  });

  test('siniri asan dosyada istek gitmez, 2 MB mesaji cikar', () async {
    final server = _CapturingServer();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = server;
    final bytes = Uint8List(3 * 1024 * 1024 + 1)..setAll(0, _pngSignature);

    await expectLater(
      ApiProductRepository(dio).uploadImage('1', bytes),
      throwsA(isA<DioException>()
          .having((e) => e.response?.statusCode, 'status', 400)
          .having(apiErrorMessage, 'mesaj', 'Görsel en fazla 2 MB olabilir.')),
    );
    expect(server.requests, isEmpty);
  });

  test('token suresi dolmussa dosya yalnizca yenilemeden sonra gider',
      () async {
    final server = _CapturingServer();
    final dio = _authorizedDio(server, refresh: () async => 'yeni');

    await ApiProductRepository(dio)
        .uploadImage('1', Uint8List.fromList(_pngSignature));

    expect(server.requests, [
      'GET /auth/me Bearer eski',
      'GET /auth/me Bearer yeni',
      'PUT /products/1/image Bearer yeni',
    ]);
  });

  test('token yenilenemezse dosya hic gonderilmez', () async {
    final server = _CapturingServer();
    final dio = _authorizedDio(server, refresh: () async => null);

    await expectLater(
      ApiProductRepository(dio)
          .uploadImage('1', Uint8List.fromList(_pngSignature)),
      throwsA(isA<DioException>()
          .having((e) => e.response?.statusCode, 'status', 401)),
    );
    expect(server.requests, ['GET /auth/me Bearer eski']);
  });
}
