/// Kullanici rolleri. Arayuzdeki rol kontrolu yalnizca gorunum icindir;
/// asil yetki kontrolu sunucudadir (CLAUDE.md §8).
enum UserRole {
  admin('Admin', 'Yönetici'),
  staff('Staff', 'Personel'),
  salesRep('SalesRep', 'Satış Temsilcisi'),
  dealer('Dealer', 'Bayi');

  const UserRole(this.apiName, this.label);

  /// API'deki adi ("SalesRep").
  final String apiName;

  /// Ekranda gorunen Turkce ad.
  final String label;

  /// Bayi siparis vermez, yalnizca katalog, kendi fiyatlari ve kendi
  /// siparislerini gorur (D-028).
  bool get canPlaceOrders => this != dealer;

  bool get isDealer => this == dealer;

  /// Yonetim ekranlari (musteri, fiyat listesi, ozel fiyat) yalnizca admin.
  bool get isAdmin => this == admin;

  /// Raporlar (sipariş özeti) Admin ve Personel. Personel Yönetim sekmesinde
  /// yalnızca raporları görür.
  bool get canViewReports => this == admin || this == staff;

  static UserRole fromApi(String value) => UserRole.values.firstWhere(
        (r) => r.apiName == value,
        orElse: () => throw FormatException('Bilinmeyen rol: $value'),
      );
}
