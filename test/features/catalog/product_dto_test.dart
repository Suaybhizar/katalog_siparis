import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/catalog/data/product_dto.dart';
import 'package:katalog_siparis/features/catalog/domain/price_source.dart';

Map<String, dynamic> _json(
        {Object? price = '75.00', Object? basePrice = '89.90'}) =>
    {
      'barcode': '8690000000012',
      'name': 'Nemlendirici Yüz Kremi 50 ml',
      'brand': {'id': 1, 'name': 'Örnek Marka A'},
      'category': {'id': 5, 'name': 'Güneş Bakımı'},
      'unit': 'Adet',
      'packSize': 24,
      'vatRate': 20.00,
      'price': price,
      'priceSource': 'Special',
      if (basePrice != null) 'basePrice': basePrice,
      'imageUrl': 'https://localhost:7001/images/products/8690000000012.jpg',
    };

void main() {
  test('API JSON domain modeline cevrilir, metin tutar kurusa gecer', () {
    final product = ProductDto.fromJson(_json()).toDomain();

    expect(product.barcode, '8690000000012');
    expect(product.brandId, 1);
    expect(product.brand, 'Örnek Marka A');
    expect(product.categoryId, 5);
    expect(product.category, 'Güneş Bakımı');
    expect(product.priceKurus, 7500);
    expect(product.priceSource, PriceSource.special);
    expect(product.basePriceKurus, 8990);
    expect(product.vatRate, 20);
    expect(product.unitsPerCase, 24);
    expect(product.imageUrl, endsWith('/8690000000012.jpg'));
    expect(product.priceWithVatKurus, 9000);
  });

  test('kucuk gorsel adresi okunur; eski gorselde null', () {
    expect(ProductDto.fromJson(_json()).toDomain().thumbnailUrl, isNull);
    final product = ProductDto.fromJson({
      ..._json(),
      'thumbnailUrl': 'https://localhost:7001/images/products/k.webp',
    }).toDomain();
    expect(product.thumbnailUrl, endsWith('/k.webp'));
  });

  test('bayiye basePrice gelmez; null kalir', () {
    final product = ProductDto.fromJson(_json(basePrice: null)).toDomain();
    expect(product.basePriceKurus, isNull);
  });

  test('sayi olarak gelen tutar da double hatasi olmadan cevrilir', () {
    // 0.29 * 100 = 28.999999999999996; metin uzerinden okununca 29.
    expect(ProductDto.fromJson(_json(price: 0.29)).toDomain().priceKurus, 29);
  });

  test('fiyat kaynaklari', () {
    expect(priceSourceFromApi('Special'), PriceSource.special);
    expect(priceSourceFromApi('CustomerList'), PriceSource.priceList);
    expect(priceSourceFromApi('DefaultList'), PriceSource.general);
    expect(priceSourceFromApi('Base'), PriceSource.general);
    expect(priceSourceFromApi(null), PriceSource.general);
  });

  test('sayfa JSON\'u', () {
    final page = productPageFromJson({
      'items': [_json()],
      'page': 2,
      'pageSize': 1,
      'totalCount': 3,
    });
    expect(page.items.single.barcode, '8690000000012');
    expect(page.hasMore, isTrue);
  });
}
