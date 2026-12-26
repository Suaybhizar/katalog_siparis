import 'ean13.dart';

/// Okutulan veya elle yazilan barkodun kurallari. Sunucudakiyle ayni
/// (ProductInputValidator): yalnizca rakam, en fazla 32 hane, 13 haneliyse
/// EAN-13 kontrol hanesi dogru (D-023).
const maxBarcodeLength = 32;

final RegExp _digits = RegExp(r'^\d+$');

/// Barkod gecersizse ekranda gosterilecek mesaj, gecerliyse null.
String? barcodeError(String code) {
  if (code.isEmpty) return 'Barkod yazın.';
  if (!_digits.hasMatch(code)) return 'Barkod yalnızca rakamlardan oluşur.';
  if (code.length > maxBarcodeLength) {
    return 'Barkod en fazla $maxBarcodeLength hane olabilir.';
  }
  if (code.length == 13 && !isValidEan13(code)) {
    return 'Barkod hatalı; rakamları kontrol edin.';
  }
  return null;
}

/// Kameradan gelen metin; gecerli barkod degilse null (okuma atlanir).
String? barcodeFromScan(String raw) {
  final code = raw.trim();
  return barcodeError(code) == null ? code : null;
}

/// Ayni urunu gosterebilecek yazimlar, birebir olan basta. UPC-A 12 hanedir;
/// ayni barkod EAN-13 olarak basinda 0 ile 13 hane yazilir.
List<String> barcodeCandidates(String code) => [
      code,
      if (code.length == 12)
        '0$code'
      else if (code.length == 13 && code.startsWith('0'))
        code.substring(1),
    ];
