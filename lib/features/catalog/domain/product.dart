/// Urun modeli. Saf Dart: JSON, Dio veya Flutter bilmez.
/// API'den gelen veri data/product_dto.dart ile bu modele cevrilir.
class Product {
  const Product({
    required this.barcode,
    required this.name,
    required this.brand,
    required this.category,
    required this.priceKurus,
    required this.vatRate,
    this.unitsPerCase,
    this.imageUrl,
  });

  /// Urun anahtari.
  final String barcode;
  final String name;
  final String brand;
  final String category;

  /// KDV haric birim fiyat, kurus cinsinden (89,90 TL -> 8990).
  /// Para tutarlari double tutulmaz: 0.1 + 0.2 gibi yuvarlama hatalari
  /// sepet ve siparis toplamlarinda kurus farki cikarir.
  final int priceKurus;

  /// KDV orani, yuzde olarak (ornek: 20).
  final int vatRate;

  final int? unitsPerCase;
  final String? imageUrl;

  /// KDV dahil birim fiyat, kurusa yuvarlanmis.
  int get priceWithVatKurus => (priceKurus * (100 + vatRate) / 100).round();
}
