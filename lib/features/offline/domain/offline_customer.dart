import '../../catalog/domain/price_source.dart';

/// Cevrimdisi siparis verilebilecek musteri ve genel fiyattan ayrilan
/// fiyatlari. Onceligi sunucu cozmustur.
class OfflineCustomer {
  const OfflineCustomer({
    required this.id,
    required this.code,
    required this.name,
    this.city,
    this.prices = const [],
  });

  final String id;
  final String code;
  final String name;
  final String? city;
  final List<OfflinePrice> prices;
}

class OfflinePrice {
  const OfflinePrice({
    required this.barcode,
    required this.priceKurus,
    required this.source,
  });

  final String barcode;
  final int priceKurus;
  final PriceSource source;
}

/// Satis temsilcisinin atanmis musterilerinin tamami.
abstract interface class OfflineCustomerSource {
  Future<List<OfflineCustomer>> getAll();
}
