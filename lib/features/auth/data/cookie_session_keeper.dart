import '../../../core/storage/token_storage.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_session.dart';
import '../domain/session_keeper.dart';

/// Web: refresh token tarayicinin HttpOnly cerezinde, access token yalnizca
/// bellekte (D-054). Sayfadaki bir script ikisini de depodan okuyamaz.
///
/// Sekmeler ayni cerezi paylasir. Iki sekme ayni anda yenilerse biri 401
/// alir; o sirada tarayicida yeni cerez vardir, kisa bekleyip bir kez daha
/// denemek yeter (D-029).
class CookieSessionKeeper implements SessionKeeper {
  CookieSessionKeeper({
    required this.storage,
    required this.repository,
    required this.sharedWait,
  });

  /// Cikis sunucuya ulasmadiysa cerez silinememistir; sonraki acilista
  /// oturum geri gelmesin diye depoya yazilan isaret. Gizli bilgi degildir.
  static const signedOutMark = 'signed-out';

  final TokenStorage storage;
  final AuthRepository repository;
  final Duration sharedWait;

  @override
  Future<AuthSession?> restore() async {
    if (await _read() == signedOutMark) {
      if (await repository.signOut(null)) await _clear();
      return null;
    }
    // Cerezden onceki surum token'lari burada tutuyordu.
    await _clear();
    return _refresh();
  }

  @override
  Future<void> save(AuthSession session) => _clear();

  @override
  Future<AuthSession?> renew(AuthSession current) => _refresh();

  @override
  Future<void> end(AuthSession? session) async {
    if (await repository.signOut(null)) return;
    try {
      await storage.write(signedOutMark);
    } on Object {
      // Depo kapaliysa yapilacak bir sey yok; bellekteki oturum yine silinir.
    }
  }

  Future<AuthSession?> _refresh() async {
    try {
      return await repository.refresh(null);
    } on AuthException catch (e) {
      if (!e.sessionExpired) rethrow;
    }
    await Future<void>.delayed(sharedWait);
    try {
      return await repository.refresh(null);
    } on AuthException catch (e) {
      if (!e.sessionExpired) rethrow;
      return null;
    }
  }

  Future<String?> _read() async {
    try {
      return await storage.read();
    } on Object {
      return null;
    }
  }

  Future<void> _clear() async {
    try {
      await storage.delete();
    } on Object {
      // Tarayici deposu kapali olabilir (gizli pencere).
    }
  }
}
