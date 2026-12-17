import 'customer.dart';

/// Yonetim ekrani icin musteri ayrintisi. Kisisel veri (vergi no, telefon,
/// e-posta, adres) yalnizca burada; sunucu her goruntulemeyi denetim
/// kaydina yazar (KVKK).
class CustomerDetail {
  const CustomerDetail({
    required this.id,
    required this.code,
    required this.name,
    required this.rowVersion,
    this.taxNumber,
    this.taxOffice,
    this.phone,
    this.email,
    this.address,
    this.city,
    this.priceListId,
    this.priceListName,
    this.salesRepUserId,
    this.salesRepName,
    this.isActive = true,
  });

  final String id;
  final String code;
  final String name;
  final String? taxNumber;
  final String? taxOffice;
  final String? phone;
  final String? email;
  final String? address;
  final String? city;
  final int? priceListId;
  final String? priceListName;
  final int? salesRepUserId;
  final String? salesRepName;
  final bool isActive;

  /// Eszamanlilik belirteci (sunucudaki RowVersion, base64). Guncellemede
  /// geri gonderilir; arada baskasi degistirdiyse sunucu 409 doner.
  final String rowVersion;

  Customer toSummary() => Customer(
        id: id,
        code: code,
        name: name,
        city: city,
        priceListId: priceListId,
        priceListName: priceListName,
        isActive: isActive,
      );

  CustomerDraft toDraft() => CustomerDraft(
        code: code,
        name: name,
        taxNumber: taxNumber,
        taxOffice: taxOffice,
        phone: phone,
        email: email,
        address: address,
        city: city,
        priceListId: priceListId,
        salesRepUserId: salesRepUserId,
        isActive: isActive,
      );
}

/// Formdan gelen musteri bilgisi (ekleme ve guncelleme). Kod yalnizca
/// eklemede kullanilir; sonradan degismez.
class CustomerDraft {
  const CustomerDraft({
    required this.code,
    required this.name,
    this.taxNumber,
    this.taxOffice,
    this.phone,
    this.email,
    this.address,
    this.city,
    this.priceListId,
    this.salesRepUserId,
    this.isActive = true,
  });

  final String code;
  final String name;
  final String? taxNumber;
  final String? taxOffice;
  final String? phone;
  final String? email;
  final String? address;
  final String? city;
  final int? priceListId;
  final int? salesRepUserId;
  final bool isActive;
}

/// Seciciler icin secenek (fiyat listesi, satis temsilcisi).
class LookupOption {
  const LookupOption({required this.id, required this.name, this.note});

  final int id;
  final String name;

  /// Kisa aciklama (ornek: "Varsayılan").
  final String? note;

  @override
  bool operator ==(Object other) =>
      other is LookupOption && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// Form dogrulamasi: sunucudaki kurallarla ayni (FluentValidation). Sunucu
/// yine dogrular; bu yalnizca kullaniciya hizli geri bildirim icindir.
abstract final class CustomerRules {
  static String? code(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Müşteri kodu zorunludur.';
    if (v.length > 20) return 'Müşteri kodu en fazla 20 karakter olabilir.';
    return null;
  }

  static String? name(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Unvan zorunludur.';
    if (v.length > 200) return 'Unvan en fazla 200 karakter olabilir.';
    return null;
  }

  static final _taxNumber = RegExp(r'^[0-9]{10,11}$');

  static String? taxNumber(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return null;
    return _taxNumber.hasMatch(v)
        ? null
        : 'Vergi numarası 10 (VKN) veya 11 (TCKN) haneli olmalıdır.';
  }

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+$');

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return null;
    if (v.length > 256) return 'E-posta en fazla 256 karakter olabilir.';
    return _email.hasMatch(v) ? null : 'E-posta adresi geçersiz.';
  }

  static String? Function(String?) maxLength(int max, String label) =>
      (value) => (value?.trim().length ?? 0) > max
          ? '$label en fazla $max karakter olabilir.'
          : null;
}
