import 'auth_repository.dart';
import 'auth_session.dart';

/// Oturumun acilislar arasinda nasil korundugu. Android'de token'lar guvenli
/// depoda (D-026), web'de refresh token HttpOnly cerezde durur (D-054).
abstract interface class SessionKeeper {
  /// Acilista onceki oturum; yoksa null. Gecici hatada (baglanti yok)
  /// [AuthException] firlatir: "oturum yok" ile karistirilmamali.
  Future<AuthSession?> restore();

  /// Yeni giris yapildi.
  Future<void> save(AuthSession session);

  /// Yeni token'li oturum; sunucu oturumu bitirdiyse null. Gecici hatada
  /// [AuthException] firlatir. Donen oturum, baska sekmede giris yapan farkli
  /// bir kullaniciya ait olabilir.
  Future<AuthSession?> renew(AuthSession current);

  /// Cikis. Sunucuya ulasilamasa da oturum bu cihazda yeniden acilmaz.
  Future<void> end(AuthSession? session);
}
