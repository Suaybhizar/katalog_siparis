import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/catalog/data/product_dto.dart';

void main() {
  test('API JSON domain modeline cevrilir, fiyat kurusa gecer', () {
    final product = ProductDto.fromJson({
      'barcode': '8690000000011',
      'name': 'Nemlendirici Yüz Kremi 50 ml',
      'brand': 'Örnek Marka A',
      'category': 'Cilt Bakımı',
      'price': 89.9,
      'vatRate': 20,
      'unitsPerCase': 24,
      'imageUrl': null,
    }).toDomain();

    expect(product.barcode, '8690000000011');
    expect(product.priceKurus, 8990);
    expect(product.vatRate, 20);
    expect(product.unitsPerCase, 24);
    expect(product.imageUrl, isNull);
    expect(product.priceWithVatKurus, 10788);
  });

  test('ondalik yuvarlama hatasi kurusa yansimaz', () {
    // 0.29 * 100 = 28.999999999999996; round() ile 29.
    final product = ProductDto.fromJson({
      'barcode': '1',
      'name': 'Deneme',
      'price': 0.29,
      'vatRate': 20,
    }).toDomain();
    expect(product.priceKurus, 29);
    expect(product.brand, '');
  });
}
