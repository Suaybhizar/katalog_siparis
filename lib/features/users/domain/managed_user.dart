import '../../auth/domain/user_role.dart';

/// Yonetim ekraninin kullanicisi.
class ManagedUser {
  const ManagedUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    required this.isActive,
    required this.rowVersion,
    this.customer,
    this.isLockedOut = false,
    this.orderPermission,
  });

  final int id;
  final String email;
  final String fullName;
  final UserRole role;
  final UserCustomer? customer;
  final bool isActive;

  /// Cok sayida hatali giristen sonra gecici kilit.
  final bool isLockedOut;

  /// Siparis durumunu degistirme izni; null: izin yok.
  final OrderPermission? orderPermission;

  bool get canChangeOrderStatus => orderPermission != null;

  /// Okunan surum; guncellemede geri gonderilir (eszamanlilik).
  final String rowVersion;

  UserDraft toDraft() => UserDraft(
        fullName: fullName,
        role: role,
        customer: customer,
        isActive: isActive,
        canChangeOrderStatus: canChangeOrderStatus,
      );
}

/// Izni hangi yonetici ne zaman verdi (D-057). Sunucu yazar.
class OrderPermission {
  const OrderPermission({required this.grantedByName, required this.grantedAt});

  final String grantedByName;
  final DateTime grantedAt;
}

/// Bayinin bagli oldugu musteri. Yalnizca kimlik ve ad: musteri ayrintisi
/// kisisel veri icerir, burada gerekmez (KVKK).
class UserCustomer {
  const UserCustomer({required this.id, required this.name});

  final String id;
  final String name;
}

class UserDraft {
  const UserDraft({
    required this.fullName,
    required this.role,
    this.customer,
    this.isActive = true,
    this.canChangeOrderStatus = false,
  });

  final String fullName;
  final UserRole role;

  /// Yalnizca bayide dolu.
  final UserCustomer? customer;
  final bool isActive;

  /// Yalnizca Personel ve Satis Temsilcisinde true olabilir.
  final bool canChangeOrderStatus;

  bool sameFieldsAs(UserDraft other) =>
      fullName == other.fullName &&
      role == other.role &&
      customer?.id == other.customer?.id &&
      isActive == other.isActive &&
      canChangeOrderStatus == other.canChangeOrderStatus;
}

/// GET /users sorgusu.
class UserQuery {
  const UserQuery(
      {this.role, this.isActive, this.page = 1, this.pageSize = 30});

  final UserRole? role;

  /// null: aktif ve pasif birlikte.
  final bool? isActive;
  final int page;
  final int pageSize;
}

/// Form dogrulamasi: sunucudaki kurallarla ayni.
abstract final class UserRules {
  static const minPasswordLength = 10;
  static const passwordHint =
      'En az $minPasswordLength karakter, en az bir harf ve bir rakam.';
  static const customerRequiredMessage =
      'Bayi kullanıcısı bir müşteriye bağlanmalıdır.';

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+$');
  static final _letter = RegExp(r'\p{L}', unicode: true);
  static final _digit = RegExp(r'\p{Nd}', unicode: true);

  static String? fullName(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Ad soyad zorunludur.';
    if (v.length > 200) return 'Ad soyad en fazla 200 karakter olabilir.';
    return null;
  }

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'E-posta zorunludur.';
    if (v.length > 256) return 'E-posta en fazla 256 karakter olabilir.';
    if (!_email.hasMatch(v)) return 'E-posta adresi geçersiz.';
    return null;
  }

  static String? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Şifre zorunludur.';
    if (v.length < minPasswordLength) {
      return 'Şifre en az $minPasswordLength karakter olmalıdır.';
    }
    if (v.length > 200) return 'Şifre en fazla 200 karakter olabilir.';
    if (!_letter.hasMatch(v) || !_digit.hasMatch(v)) {
      return 'Şifre en az bir harf ve bir rakam içermelidir.';
    }
    return null;
  }
}
