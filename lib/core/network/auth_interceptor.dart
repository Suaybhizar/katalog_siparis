import 'package:dio/dio.dart';

/// Her istege `Authorization: Bearer` ekler; 401 gelirse token'i bir kez
/// yenileyip istegi tekrarlar. Yenileme basarisizsa hata oldugu gibi doner
/// (oturum kapatma isini [refreshAccessToken] yapar).
///
/// QueuedInterceptor hatalari sirayla isler: ayni anda gelen iki 401'den
/// ikincisi, birincinin yeniledigi token'i gorur ve yeniden yenileme
/// yapmadan istegi tekrarlar.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required this.dio,
    required this.readAccessToken,
    required this.refreshAccessToken,
  });

  /// Bu interceptor'in bagli oldugu Dio; baglanti katmani (adapter)
  /// tekrar denemede paylasilir.
  final Dio dio;
  final Future<String?> Function() readAccessToken;

  /// Yeni access token; yenilenemediyse null.
  final Future<String?> Function() refreshAccessToken;

  static const _retriedKey = 'auth_retried';

  /// Tekrar deneme bu interceptor'i tasimayan ayri bir Dio ile gider:
  /// ayni Dio ile gonderilip yine 401 alirsa, hatasi bu kuyrugun arkasina
  /// girer ve kuyruk kendini bekleyerek kilitlenirdi.
  late final Dio _retryDio = Dio()..httpClientAdapter = dio.httpClientAdapter;

  @override
  Future<void> onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    final token = await readAccessToken();
    if (token != null) options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }

  @override
  Future<void> onError(
      DioException err, ErrorInterceptorHandler handler) async {
    final request = err.requestOptions;
    if (err.response?.statusCode != 401 || request.extra[_retriedKey] == true) {
      return handler.next(err);
    }

    final sent = request.headers['Authorization'];
    final current = await readAccessToken();
    final token = current != null && sent != 'Bearer $current'
        ? current // baska bir istek zaten yeniledi
        : await refreshAccessToken();
    if (token == null) return handler.next(err);

    try {
      request.headers['Authorization'] = 'Bearer $token';
      request.extra[_retriedKey] = true;
      // FormData bir kez okunabilir; tekrar icin kopyasi gerekir.
      final data = request.data;
      if (data is FormData) request.data = data.clone();
      handler.resolve(await _retryDio.fetch<dynamic>(request));
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}
