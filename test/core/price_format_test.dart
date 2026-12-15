import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/formatting/price_format.dart';

void main() {
  group('formatKurus', () {
    test('binlik ayraci nokta, ondalik ayraci virgul', () {
      expect(formatKurus(123456), '₺1.234,56');
    });

    test('kurus kismi her zaman iki hane', () {
      expect(formatKurus(8990), '₺89,90');
      expect(formatKurus(14900), '₺149,00');
      expect(formatKurus(5), '₺0,05');
    });

    test('KDV haric etiket', () {
      expect(formatKurusExVat(8990), '₺89,90 + KDV');
    });
  });
}
