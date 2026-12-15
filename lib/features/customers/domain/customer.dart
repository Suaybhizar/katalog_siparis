/// Siparis verilen musteri (bayi, eczane, parfumeri...).
class Customer {
  const Customer({
    required this.id,
    required this.name,
    required this.city,
    this.taxNumber,
    this.priceListName,
  });

  final String id;
  final String name;
  final String city;
  final String? taxNumber;

  /// Musteriye atanmis fiyat listesinin adi (ornek: "Bayi"). Yoksa genel liste.
  final String? priceListName;
}
