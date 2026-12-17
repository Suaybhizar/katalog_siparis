/// Ozel fiyat olmasaydi musterinin gorecegi fiyatin kaynagi (D-032).
enum FallbackSource {
  customerList('müşterinin fiyat listesi'),
  defaultList('varsayılan liste'),
  base('temel fiyat');

  const FallbackSource(this.label);

  final String label;
}

/// Musteriye ozel urun fiyati (KDV haric, kurus). Fiyat onceliginde en
/// ustte; [fallbackKurus] ozel fiyat silinirse gecerli olacak fiyattir.
class CustomerPrice {
  const CustomerPrice({
    required this.productId,
    required this.barcode,
    required this.productName,
    required this.brandName,
    required this.priceKurus,
    required this.fallbackKurus,
    required this.fallbackSource,
  });

  final int productId;
  final String barcode;
  final String productName;
  final String brandName;
  final int priceKurus;
  final int fallbackKurus;
  final FallbackSource fallbackSource;
}
