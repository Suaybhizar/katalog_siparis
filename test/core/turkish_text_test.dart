import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/text/turkish_text.dart';

void main() {
  group('turkishToLowerCase', () {
    test('I ve İ Turkce kurala gore kuculur', () {
      expect(turkishToLowerCase('IŞIK'), 'ışık');
      expect(turkishToLowerCase('İLAÇ'), 'ilaç');
      expect(turkishToLowerCase('ONARICI'), 'onarıcı');
    });
  });

  test('turkishToUpperCase: i harfi İ, ı harfi I olur', () {
    expect(turkishToUpperCase('ipek ışık'), 'İPEK IŞIK');
  });

  group('normalizeForSearch', () {
    test('Turkce harfler ASCII karsiligina iner', () {
      expect(normalizeForSearch('Şampuan Onarıcı'), 'sampuan onarici');
      expect(normalizeForSearch('GÜNEŞ KREMİ'), 'gunes kremi');
    });

    test('farkli yazimlar ayni sonucu verir', () {
      final expected = normalizeForSearch('Şampuan');
      expect(normalizeForSearch('sampuan'), expected);
      expect(normalizeForSearch('ŞAMPUAN'), expected);
      expect(normalizeForSearch('şampuan'), expected);
    });

    test('bosluklari kirpar ve teke indirir', () {
      expect(normalizeForSearch('  saç   kremi '), 'sac kremi');
    });
  });
}
