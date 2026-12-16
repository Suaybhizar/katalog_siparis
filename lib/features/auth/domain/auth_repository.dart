import 'auth_session.dart';

abstract interface class AuthRepository {
  /// Hatali bilgide [AuthException] firlatir.
  Future<AuthSession> signIn({required String email, required String password});

  /// Refresh token'i yenisiyle degistirir. Oturum gecersizse
  /// [AuthException] (sessionExpired) firlatir.
  Future<AuthSession> refresh(String refreshToken);

  /// Refresh token'i sunucuda iptal eder. Hata olsa da cikis yapilir.
  Future<void> signOut(String refreshToken);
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
