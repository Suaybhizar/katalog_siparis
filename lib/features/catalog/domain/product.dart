import 'price_source.dart';

/// Urun modeli. Saf Dart: JSON, Dio veya Flutter bilmez.
/// API'den gelen veri data/product_dto.dart ile bu modele cevrilir.
class Product {
  const Product({
    required this.barcode,
    required this.name,
    required this.brandId,
    required this.brand,
    required this.categoryId,
    required this.category,
    required this.priceKurus,
    required this.vatRate,
    this.priceSource = PriceSource.general,
    this.basePriceKurus,
    this.unitsPerCase,
    this.imageUrl,
    this.thumbnailUrl,
  });

  /// Urun anahtari.
  final String barcode;
  final String name;
  final int brandId;
  final String brand;
  final int categoryId;
  final String category;

  /// KDV haric birim fiyat, kurus cinsinden (89,90 TL -> 8990).
  /// Sunucu istenen musteriye gore cozer (ozel fiyat → liste → genel).
  /// Para tutarlari double tutulmaz: 0.1 + 0.2 gibi yuvarlama hatalari
  /// sepet ve siparis toplamlarinda kurus farki cikarir.
  final int priceKurus;

  /// [priceKurus]'un kaynagi.
  final PriceSource priceSource;

  /// Genel (temel) fiyat, kurus. Bayiye gonderilmez; o zaman null.
  final int? basePriceKurus;

  /// KDV orani, yuzde olarak (ornek: 20).
  final int vatRate;

  /// Koli ici adet (API'de packSize).
  final int? unitsPerCase;
  final String? imageUrl;

  /// Listeler icin kucuk kopya (en fazla 320 px). Eski gorsellerde yoktur;
  /// o zaman [imageUrl] kullanilir.
  final String? thumbnailUrl;

  /// KDV dahil birim fiyat, kurusa yuvarlanmis.
  int get priceWithVatKurus => (priceKurus * (100 + vatRate) / 100).round();
}
