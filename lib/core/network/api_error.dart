import 'package:dio/dio.dart';

/// Sunucu hatasini kullaniciya gosterilecek Turkce mesaja cevirir.
///
/// API hatalari ProblemDetails bicimindedir: `title` Turkce ve kullaniciya
/// gosterilebilir; dogrulama hatalarinda `errors` alan bazinda mesaj icerir.
String apiErrorMessage(Object error) {
  if (error is! DioException) return 'Beklenmeyen bir hata oluştu.';

  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.connectionError:
      return 'Sunucuya bağlanılamadı. İnternet bağlantınızı kontrol edip tekrar deneyin.';
    default:
      break;
  }

  final data = error.response?.data;
  if (data is Map) {
    final errors = data['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) return '${first.first}';
    }
    final title = data['title'];
    if (title is String && title.isNotEmpty) return title;
  }

  return switch (error.response?.statusCode) {
    401 => 'Oturumunuzun süresi doldu, lütfen tekrar giriş yapın.',
    403 => 'Bu işlem için yetkiniz yok.',
    404 => 'Kayıt bulunamadı.',
    429 => 'Çok fazla deneme yapıldı. Lütfen biraz sonra tekrar deneyin.',
    _ => 'Beklenmeyen bir hata oluştu.',
  };
}

/// Baglanti yoksa veya zaman asimi olduysa true.
bool isConnectionError(Object error) =>
    error is DioException &&
    (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout);
