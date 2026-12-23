/// Durum degisikligi reddedildi (sahte depoda; gercek API'de 403/409).
/// Mesaj kullaniciya gosterilir.
class OrderActionException implements Exception {
  const OrderActionException(this.message);

  final String message;

  @override
  String toString() => message;
}
