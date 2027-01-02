/// Sifre kurali (D-061). Yaygin sifre listesi ve e-posta denetimi yalnizca
/// sunucudadir; hatasi alanin altinda gosterilir.
abstract final class PasswordRules {
  static const minLength = 10;
  static const maxLength = 200;
  static const hint = 'En az $minLength karakter. Birkaç kelimelik bir cümle '
      'hem güçlü hem akılda kalıcıdır.';

  static String? validate(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Şifre zorunludur.';
    if (v.length < minLength) {
      return 'Şifre en az $minLength karakter olmalıdır.';
    }
    if (v.length > maxLength) {
      return 'Şifre en fazla $maxLength karakter olabilir.';
    }
    return null;
  }
}
