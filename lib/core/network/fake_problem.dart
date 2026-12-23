import 'package:dio/dio.dart';

/// Sahte repository'lerin hatasi: API'nin ProblemDetails yanitiyla ayni
/// bicimde DioException. Boylece ekranlar sahte modda da 400/404/409'u
/// gercek API'deki gibi gosterir (apiErrorMessage, apiFieldErrors).
/// API deposu da istek gondermeden reddettigi dosya icin kullanir.
DioException fakeProblem(
  int status,
  String title, {
  String path = '/',
  Map<String, List<String?>>? errors,
}) {
  final request = RequestOptions(path: path);
  return DioException(
    requestOptions: request,
    type: DioExceptionType.badResponse,
    response: Response(
      requestOptions: request,
      statusCode: status,
      data: {
        'status': status,
        'title': title,
        if (errors != null) 'errors': errors,
      },
    ),
  );
}
