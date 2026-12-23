import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/catalog/data/api_product_repository.dart';

class _CapturingServer implements HttpClientAdapter {
  late RequestOptions request;
  late String body;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    request = options;
    body =
        latin1.decode(await requestStream!.expand((chunk) => chunk).toList());
    return ResponseBody.fromString(
      '{"imageUrl":"https://api.test/images/products/1.png?v=5"}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType]
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('gorsel file alaninda, icerikten algilanan turle PUT edilir', () async {
    final server = _CapturingServer();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = server;
    final bytes = Uint8List.fromList(
        [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2]);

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
}
