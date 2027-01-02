import 'package:dio/dio.dart';

import '../domain/account_repository.dart';

/// Token ekleyen istemciyi kullanir; /auth altindaki diger uclar gibi
/// oturumsuz degildir.
class ApiAccountRepository implements AccountRepository {
  const ApiAccountRepository(this._dio);

  final Dio _dio;

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) =>
      _dio.post<void>('/auth/password', data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      });
}
