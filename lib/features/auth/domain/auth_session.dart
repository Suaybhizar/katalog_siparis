import 'user_role.dart';

/// Oturumdaki kullanici.
class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.customerId,
  });

  final int id;
  final String email;
  final String fullName;
  final UserRole role;

  /// Yalnizca bayide dolu: bayinin bagli oldugu musteri.
  final String? customerId;
}

/// Giris sonucu: kisa omurlu access token + rotasyonlu refresh token.
class AuthSession {
  const AuthSession({
    required this.user,
    required this.accessToken,
    required this.accessTokenExpiresAt,
    this.refreshToken,
    required this.refreshTokenExpiresAt,
  });

  final AppUser user;
  final String accessToken;
  final DateTime accessTokenExpiresAt;

  /// Web'de null: HttpOnly cerezdedir, uygulama goremez (D-054).
  final String? refreshToken;
  final DateTime refreshTokenExpiresAt;

  bool isRefreshExpired(DateTime now) => !refreshTokenExpiresAt.isAfter(now);
}
