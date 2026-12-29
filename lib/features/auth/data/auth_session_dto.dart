import '../domain/auth_session.dart';
import '../domain/user_role.dart';

/// API yaniti ve cihazda saklanan oturum ayni JSON bicimindedir.
abstract final class AuthSessionDto {
  static AuthSession fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>;
    final customerId = user['customerId'];
    return AuthSession(
      user: AppUser(
        id: (user['id'] as num).toInt(),
        email: user['email'] as String,
        fullName: user['fullName'] as String,
        role: UserRole.fromApi(user['role'] as String),
        customerId: customerId?.toString(),
      ),
      accessToken: json['accessToken'] as String,
      accessTokenExpiresAt: _utc(json['accessTokenExpiresAt'] as String),
      refreshToken: json['refreshToken'] as String?,
      refreshTokenExpiresAt: _utc(json['refreshTokenExpiresAt'] as String),
    );
  }

  static Map<String, dynamic> toJson(AuthSession s) => {
        'accessToken': s.accessToken,
        'accessTokenExpiresAt':
            s.accessTokenExpiresAt.toUtc().toIso8601String(),
        'refreshToken': s.refreshToken,
        'refreshTokenExpiresAt':
            s.refreshTokenExpiresAt.toUtc().toIso8601String(),
        'user': {
          'id': s.user.id,
          'email': s.user.email,
          'fullName': s.user.fullName,
          'role': s.user.role.apiName,
          'customerId': s.user.customerId,
        },
      };

  /// Sunucu tarihleri UTC'dir; saat dilimi eki yoksa da UTC kabul edilir.
  static DateTime _utc(String value) {
    final hasZone =
        value.endsWith('Z') || RegExp(r'[+-]\d\d:\d\d$').hasMatch(value);
    return DateTime.parse(hasZone ? value : '${value}Z').toUtc();
  }
}
