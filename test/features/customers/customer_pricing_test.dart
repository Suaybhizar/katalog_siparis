import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/customers/domain/customer_pricing.dart';

void main() {
  const pricing = CustomerPricing(
    specialPrices: {'A': 900},
    priceListPrices: {'A': 950, 'B': 1900},
  );

  test('Ozel fiyat fiyat listesinden once gelir', () {
    final price = pricing.resolve('A', 1000);
    expect(price.unitPriceKurus, 900);
    expect(price.source, PriceSource.special);
  });

  test('Ozel fiyat yoksa fiyat listesi kullanilir', () {
    final price = pricing.resolve('B', 2000);
    expect(price.unitPriceKurus, 1900);
    expect(price.source, PriceSource.priceList);
  });

  test('Hicbiri yoksa genel fiyat kullanilir', () {
    final price = pricing.resolve('C', 3000);
    expect(price.unitPriceKurus, 3000);
    expect(price.source, PriceSource.general);
  });

  test('Musteri secilmemisse herkes genel fiyati gorur', () {
    final price = CustomerPricing.general.resolve('A', 1000);
    expect(price.unitPriceKurus, 1000);
    expect(price.source, PriceSource.general);
  });
}
