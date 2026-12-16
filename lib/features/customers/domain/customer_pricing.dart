import '../../catalog/domain/price_source.dart';

export '../../catalog/domain/price_source.dart';

class ResolvedPrice {
  const ResolvedPrice({required this.unitPriceKurus, required this.source});

  /// KDV haric birim fiyat, kurus.
  final int unitPriceKurus;
  final PriceSource source;
}

/// Bir musterinin fiyat bilgisi. Fiyat sirasi:
/// 1) musteriye ozel urun fiyati, 2) musterinin fiyat listesi, 3) genel liste.
///
/// Saf Dart sinifi: Flutter'a bagli degil, birim testle dogrulanir.
class CustomerPricing {
  const CustomerPricing({
    this.specialPrices = const {},
    this.priceListPrices = const {},
  });

  /// Musteri secilmediginde kullanilir: herkes genel fiyati gorur.
  static const CustomerPricing general = CustomerPricing();

  /// Barkod -> KDV haric birim fiyat (kurus).
  final Map<String, int> specialPrices;
  final Map<String, int> priceListPrices;

  ResolvedPrice resolve(String barcode, int generalPriceKurus) {
    final special = specialPrices[barcode];
    if (special != null) {
      return ResolvedPrice(
          unitPriceKurus: special, source: PriceSource.special);
    }
    final listed = priceListPrices[barcode];
    if (listed != null) {
      return ResolvedPrice(
          unitPriceKurus: listed, source: PriceSource.priceList);
    }
    return ResolvedPrice(
      unitPriceKurus: generalPriceKurus,
      source: PriceSource.general,
    );
  }
}
