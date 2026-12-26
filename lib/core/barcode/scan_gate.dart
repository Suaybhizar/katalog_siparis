/// Kamera ayni barkodu saniyede onlarca kez bildirir. Kapi her barkodu bir
/// kez gecirir; ayni barkod, [quietPeriod] kadar gorunmedikten sonra yeniden
/// gecer. Saat disaridan verilir (test icin).
class ScanGate {
  ScanGate({this.quietPeriod = const Duration(seconds: 2)});

  final Duration quietPeriod;

  String? _last;
  DateTime? _lastSeen;

  /// [blocked]: ekranda isi bitmemis bir urun var, yeni okuma alinmaz. Bu
  /// sirada gorunen baska barkod hatirlanmaz; engel kalkinca hemen gecer.
  bool accept(String code, DateTime now, {bool blocked = false}) {
    if (code == _last && now.difference(_lastSeen!) < quietPeriod) {
      _lastSeen = now;
      return false;
    }
    if (blocked) {
      if (code == _last) _lastSeen = now;
      return false;
    }
    _last = code;
    _lastSeen = now;
    return true;
  }
}
