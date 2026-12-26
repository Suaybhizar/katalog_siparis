import 'api_error.dart';

/// Istenen bilgi cihazda yok. Mesaj kullaniciya gosterilir.
class OfflineDataException implements Exception {
  const OfflineDataException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Once sunucu, yalnizca baglanti hatasinda cihazdaki veri (D-050).
/// 401, 403, 404 gibi yanitlar yerele dusmez: sunucunun reddettigi bilgi
/// cihazdan gosterilmez.
class OfflineFallback {
  const OfflineFallback({required this.isOnline, required this.hasLocalData});

  final bool Function() isOnline;

  /// Cihazda bu kullanici icin indirilmis veri var mi?
  final Future<bool> Function() hasLocalData;

  Future<T> read<T>({
    required Future<T> Function() remote,
    required Future<T> Function() local,
  }) async {
    // Baglanti yoksa her istekte zaman asimi beklenmez.
    if (!isOnline() && await hasLocalData()) return local();
    try {
      return await remote();
    } catch (error) {
      if (!isConnectionError(error) || !await hasLocalData()) rethrow;
      return local();
    }
  }
}
