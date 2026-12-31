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

  /// Dort rol de siparis verir; bayi yalnizca kendi firmasi adina (D-044).
  bool get canPlaceOrders => true;

  /// Bayinin musterisi kendi kaydina sabittir, secemez.
  bool get canSelectCustomer => this != dealer;

  bool get isDealer => this == dealer;

  /// Siparis durumu iznini yonetici bu rollere verir (D-057); yoneticiye
  /// gerekmez, bayiye verilmez.
  bool get canHoldOrderPermission => this == staff || this == salesRep;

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
