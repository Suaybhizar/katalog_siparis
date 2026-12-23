import '../../features/auth/domain/auth_session.dart';

/// Router korumasi (saf fonksiyon, arayuzsuz test edilir).
///
/// - Oturum yukleniyor: acilis ekrani, gidilmek istenen adres `from`'da.
/// - Giris yok: /login, sonra `from` adresine donulur.
/// - Bayi sepete ve musteri secimine giremez (D-028).
/// - Yonetim ekranlarini (/admin) admin acar; Personel yalnizca /admin ve
///   raporlari (/admin/reports/...).
/// Arayuzdeki bu kontrol yalnizca gorunum icindir; yetki sunucudadir.
String? authRedirect({
  required bool loading,
  required AppUser? user,
  required Uri uri,
}) {
  final path = uri.path;
  final from = _safeFrom(uri.queryParameters['from']);

  if (loading) {
    if (path == '/splash') return null;
    return _withFrom('/splash', uri.toString());
  }

  if (user == null) {
    if (path == '/login') return null;
    return _withFrom('/login', path == '/splash' ? from : uri.toString());
  }

  if (path == '/login' || path == '/splash') {
    return from != null && _allowed(user, Uri.parse(from).path) ? from : '/';
  }

  return _allowed(user, path) ? null : '/';
}

bool _allowed(AppUser user, String path) {
  if (isAdminPath(path)) {
    if (user.role.isAdmin) return true;
    return user.role.canViewReports &&
        (path == '/admin' || path.startsWith('/admin/reports/'));
  }
  if (!user.role.isDealer) return true;
  return !(path.startsWith('/cart') || path.startsWith('/customers'));
}

bool isAdminPath(String path) => path == '/admin' || path.startsWith('/admin/');

String _withFrom(String target, String? from) => from == null || from == '/'
    ? target
    : '$target?from=${Uri.encodeComponent(from)}';

/// Yalnizca uygulama ici adres: "//kotu.site" gibi dis yonlendirmeleri engeller.
String? _safeFrom(String? from) {
  if (from == null || !from.startsWith('/') || from.startsWith('//')) {
    return null;
  }
  if (from.startsWith('/login') || from.startsWith('/splash')) return null;
  return from;
}
