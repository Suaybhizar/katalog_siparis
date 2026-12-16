/// EAN-13 barkod yardimcilari (Faz 7'de barkod okumada da kullanilacak).
library;

final RegExp _twelveDigits = RegExp(r'^\d{12}$');
final RegExp _thirteenDigits = RegExp(r'^\d{13}$');

/// 12 haneye kontrol hanesini ekler: "869000000001" -> "8690000000012".
String ean13WithCheckDigit(String first12) {
  if (!_twelveDigits.hasMatch(first12)) {
    throw ArgumentError.value(first12, 'first12', '12 rakam olmalı');
  }
  return '$first12${_checkDigit(first12)}';
}

/// 13 hane ve kontrol hanesi dogru mu?
bool isValidEan13(String barcode) =>
    _thirteenDigits.hasMatch(barcode) &&
    _checkDigit(barcode.substring(0, 12)) == int.parse(barcode[12]);

int _checkDigit(String first12) {
  var sum = 0;
  for (var i = 0; i < 12; i++) {
    final digit = first12.codeUnitAt(i) - 48;
    sum += i.isEven ? digit : digit * 3;
  }
  return (10 - sum % 10) % 10;
}
