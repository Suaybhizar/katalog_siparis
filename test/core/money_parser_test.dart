import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/formatting/money_parser.dart';

void main() {
  group('parseMoneyToKurus', () {
    test('metin tutarlar', () {
      expect(parseMoneyToKurus('89.90'), 8990);
      expect(parseMoneyToKurus('89.9'), 8990);
      expect(parseMoneyToKurus('89'), 8900);
      expect(parseMoneyToKurus('0.05'), 5);
      expect(parseMoneyToKurus('1234567.89'), 123456789);
      expect(parseMoneyToKurus(' 12.30 '), 1230);
    });

    test('sayi tutarlar double carpimi olmadan', () {
      expect(parseMoneyToKurus(89.9), 8990);
      expect(parseMoneyToKurus(89), 8900);
      expect(parseMoneyToKurus(0.29), 29); // 0.29*100 = 28.999...
      expect(parseMoneyToKurus(1.15), 115); // 1.15*100 = 114.999...
    });

    test('negatif tutar', () {
      expect(parseMoneyToKurus('-3.20'), -320);
      expect(parseMoneyToKurus(-3.2), -320);
    });

    test('ikiden fazla ondalik hane sessizce yuvarlanmaz', () {
      expect(() => parseMoneyToKurus('1.005'), throwsFormatException);
      expect(() => parseMoneyToKurus(0.1 + 0.2), throwsFormatException);
    });

    test('bozuk girdi', () {
      for (final value in [
        null,
        '',
        'abc',
        '89,90',
        '1e3',
        '.5',
        '5.',
        true,
        double.nan,
        1e21
      ]) {
        expect(() => parseMoneyToKurus(value), throwsFormatException,
            reason: '$value');
      }
    });
  });
}
