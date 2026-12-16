/// Bir fiyatin nereden geldigi. Fiyati sunucu cozer (D-032); istemci yalnizca
/// etiketi gosterir ("Ozel fiyat"). Varsayilan liste ve temel fiyat ayni
/// etiketi alir: kullanici icin ikisi de "genel fiyat".
enum PriceSource {
  special('Özel fiyat'),
  priceList('Liste fiyatı'),
  general('Genel fiyat');

  const PriceSource(this.label);
  final String label;
}
