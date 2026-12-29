import 'auth_session.dart';

abstract interface class AuthRepository {
  /// Hatali bilgide [AuthException] firlatir.
  Future<AuthSession> signIn({required String email, required String password});

  /// Refresh token'i yenisiyle degistirir. Oturum gecersizse
  /// [AuthException] (sessionExpired) firlatir.
  /// Web'de token cerezde oldugu icin null verilir (D-054).
  Future<AuthSession> refresh(String? refreshToken);

  /// Refresh token'i sunucuda iptal eder. false: sunucuya ulasilamadi;
  /// cihazda yine de cikis yapilir.
  Future<bool> signOut(String? refreshToken);
}

/// Kullaniciya gosterilecek Turkce mesajla kimlik dogrulama hatasi.
class AuthException implements Exception {
  const AuthException(this.message, {this.sessionExpired = false});

  final String message;

  /// true: sunucu oturumu reddetti (401). false: baglanti vb. gecici hata.
  final bool sessionExpired;

  @override
  String toString() => message;
}
