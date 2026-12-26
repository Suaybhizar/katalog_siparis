/// Kullanicinin onayladigi toplam sunucununkiyle tutmadi; siparis acilmadi
/// (D-051).
class PriceChangedException implements Exception {
  const PriceChangedException(this.currentTotalKurus);

  /// Sunucunun simdiki fiyatlarla hesapladigi KDV dahil toplam.
  final int currentTotalKurus;

  @override
  String toString() => 'Fiyatlar değişti.';
}
