/// Siparis verilen musteri (bayi, eczane, parfumeri...).
///
/// Liste ve secim icin ozet; vergi no, telefon gibi kisisel veriler burada
/// yok (KVKK: listede gerekmeyen veri tasinmaz). Ayrintilar yonetim
/// ekranindaki detay modelinde.
class Customer {
  const Customer({
    required this.id,
    required this.code,
    required this.name,
    this.city,
    this.priceListId,
    this.priceListName,
    this.isActive = true,
  });

  /// Sunucudaki kimlik; katalog fiyat cozumunde `customerId` olarak gider.
  final String id;

  /// Musteri kodu (ornek: C001). Degismez.
  final String code;

  /// Unvan.
  final String name;
  final String? city;

  final int? priceListId;

  /// Musteriye atanmis fiyat listesinin adi (ornek: "Bayi"). Yoksa genel liste.
  final String? priceListName;

  final bool isActive;

  @override
  bool operator ==(Object other) =>
      other is Customer &&
      other.id == id &&
      other.code == code &&
      other.name == name &&
      other.city == city &&
      other.priceListId == priceListId &&
      other.priceListName == priceListName &&
      other.isActive == isActive;

  @override
  int get hashCode =>
      Object.hash(id, code, name, city, priceListId, priceListName, isActive);
}
