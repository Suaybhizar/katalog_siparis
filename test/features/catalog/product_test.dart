import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/catalog/domain/product.dart';

Product _product({required int priceKurus, int vatRate = 20}) => Product(
      barcode: '1',
      name: 'Test',
      brandId: 1,
      brand: 'Marka',
      categoryId: 1,
      category: 'Kategori',
      priceKurus: priceKurus,
      vatRate: vatRate,
    );

void main() {
  group('Product.priceWithVatKurus', () {
    test('KDV oranini fiyata ekler', () {
      expect(_product(priceKurus: 10000).priceWithVatKurus, 12000);
    });

    test('sonucu en yakin kurusa yuvarlar', () {
      // 89,90 TL * 1,20 = 107,88 TL
      expect(_product(priceKurus: 8990).priceWithVatKurus, 10788);
      // 0,99 TL * 1,20 = 1,188 TL -> 1,19 TL
      expect(_product(priceKurus: 99).priceWithVatKurus, 119);
    });

    test('farkli KDV oranlariyla calisir', () {
      expect(_product(priceKurus: 10000, vatRate: 10).priceWithVatKurus, 11000);
      expect(_product(priceKurus: 10000, vatRate: 1).priceWithVatKurus, 10100);
      expect(_product(priceKurus: 10000, vatRate: 0).priceWithVatKurus, 10000);
    });
  });
}
