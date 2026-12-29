import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_session.dart';
import 'auth_session_dto.dart';

/// /api/v1/auth uclari. Token eklemeyen, yenileme yapmayan ayri bir Dio
/// kullanir; boylece yenileme istegi kendi kendini tetikleyemez.
class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._dio, {this.useCookie = false});

  final Dio _dio;

  /// Web: refresh token'i tarayici tasir. Baslik sunucuya cerez kullanmasini
  /// soyler; withCredentials cerezin baska porttaki API'ye de gitmesini saglar.
  final bool useCookie;

  late final Options? _options = useCookie
      ? Options(
          headers: {'X-Session-Mode': 'cookie'},
          extra: {'withCredentials': true},
        )
      : null;

  @override
  Future<AuthSession> signIn(
          {required String email, required String password}) =>
      _post('/auth/login', {'email': email, 'password': password});

  @override
  Future<AuthSession> refresh(String? refreshToken) =>
      _post('/auth/refresh', _body(refreshToken));

  @override
  Future<bool> signOut(String? refreshToken) async {
    try {
      await _dio.post<void>('/auth/logout',
          data: _body(refreshToken), options: _options);
      return true;
    } on DioException {
      return false;
    }
  }

  static Map<String, String> _body(String? refreshToken) =>
      {if (refreshToken != null) 'refreshToken': refreshToken};

  Future<AuthSession> _post(String path, Map<String, String> body) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(path,
          data: body, options: _options);
      return AuthSessionDto.fromJson(response.data!);
    } on DioException catch (e) {
      throw AuthException(
        apiErrorMessage(e),
        sessionExpired: e.response?.statusCode == 401,
      );
    }
  }
}
