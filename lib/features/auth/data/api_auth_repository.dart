import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_session.dart';
import 'auth_session_dto.dart';

/// /api/v1/auth uclari. Token eklemeyen, yenileme yapmayan ayri bir Dio
/// kullanir; boylece yenileme istegi kendi kendini tetikleyemez.
class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._dio);

  final Dio _dio;

  @override
  Future<AuthSession> signIn(
          {required String email, required String password}) =>
      _post('/auth/login', {'email': email, 'password': password});

  @override
  Future<AuthSession> refresh(String refreshToken) =>
      _post('/auth/refresh', {'refreshToken': refreshToken});

  @override
  Future<void> signOut(String refreshToken) async {
    try {
      await _dio
          .post<void>('/auth/logout', data: {'refreshToken': refreshToken});
    } on DioException {
      // Sunucuya ulasilamasa da cihazdaki oturum silinir.
    }
  }

  Future<AuthSession> _post(String path, Map<String, String> body) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(path, data: body);
      return AuthSessionDto.fromJson(response.data!);
    } on DioException catch (e) {
      throw AuthException(
        apiErrorMessage(e),
        sessionExpired: e.response?.statusCode == 401,
      );
    }
  }
}
