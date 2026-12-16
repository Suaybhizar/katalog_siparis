import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/barcode/ean13.dart';

void main() {
  test('kontrol hanesi seed barkodlariyla ayni', () {
    expect(ean13WithCheckDigit('869000000001'), '8690000000012');
    expect(ean13WithCheckDigit('869000000002'), '8690000000029');
    expect(ean13WithCheckDigit('400638133393'), '4006381333931');
  });

  test('gecerlilik', () {
    expect(isValidEan13('8690000000012'), isTrue);
    expect(isValidEan13('8690000000011'), isFalse); // eski sahte barkod
    expect(isValidEan13('869000000001'), isFalse);
    expect(isValidEan13('869000000001a'), isFalse);
  });

  test('12 rakam olmayan girdi reddedilir', () {
    expect(() => ean13WithCheckDigit('123'), throwsArgumentError);
  });
}
