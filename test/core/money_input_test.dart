import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/formatting/istanbul_time.dart';
import 'package:katalog_siparis/core/formatting/money_input.dart';

void main() {
  group('parseMoneyInput', () {
    final valid = {
      '89,90': 8990,
      '89,9': 8990,
      '89': 8900,
      '1.234,56': 123456,
      '1.234': 123400, // nokta + 3 hane: binlik
      '1.234.567,8': 123456780,
      '89.90': 8990, // virgulsuz nokta + 1-2 hane: ondalik
      '89.9': 8990,
      ' ₺ 1.234,56 ': 123456,
      '0,01': 1,
      '0': 0,
    };
    for (final e in valid.entries) {
      test('"${e.key}" -> ${e.value}', () {
        expect(parseMoneyInput(e.key), e.value);
      });
    }

    for (final bad in [
      '',
      '   ',
      '89,999', // 3 ondalik: yuvarlanmaz
      '1,2,3',
      '12.34.56',
      '1.23,45', // hatali binlik gruplama
      'abc',
      '-5',
      '12a',
      '1e3',
      '99999999999999', // 14 hane
    ]) {
      test('"$bad" gecersiz', () => expect(parseMoneyInput(bad), isNull));
    }
  });

  test('formatMoneyInput ve kurusToApi', () {
    expect(formatMoneyInput(123456), '1.234,56');
    expect(formatMoneyInput(8990), '89,90');
    expect(formatMoneyInput(5), '0,05');
    expect(formatMoneyInput(100000000), '1.000.000,00');
    expect(parseMoneyInput(formatMoneyInput(123456789)), 123456789);
    expect(kurusToApi(123456), '1234.56');
    expect(kurusToApi(5), '0.05');
  });

  group('Istanbul tarihi (UTC+3)', () {
    test('gun siniri Istanbul saatine gore', () {
      // 21:00 UTC = ertesi gun 00:00 Istanbul.
      expect(istanbulDateOf(DateTime.utc(2026, 12, 31, 20, 59)),
          DateTime.utc(2026, 12, 31));
      expect(istanbulDateOf(DateTime.utc(2026, 12, 31, 21)),
          DateTime.utc(2027, 1, 1));
      expect(formatIstanbulDate(DateTime.utc(2026, 12, 31, 21)), '01.01.2027');
    });

    test('gecerlilik araligi: ekranda iki uc dahil, sunucuda bitis haric', () {
      final from = ValidityRange.fromUtc(DateTime.utc(2027, 1, 1));
      final to = ValidityRange.toUtc(DateTime.utc(2027, 1, 31));

      expect(from, DateTime.utc(2026, 12, 31, 21));
      expect(to, DateTime.utc(2027, 1, 31, 21));
      expect(ValidityRange.firstDay(from), DateTime.utc(2027, 1, 1));
      expect(ValidityRange.lastDay(to), DateTime.utc(2027, 1, 31));
      expect(ValidityRange.fromUtc(null), isNull);
      expect(ValidityRange.lastDay(null), isNull);
    });
  });
}
