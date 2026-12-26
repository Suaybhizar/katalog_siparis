import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/application/scan_providers.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/domain/product.dart';

Product _product(String barcode, {int price = 1000}) => Product(
      barcode: barcode,
      name: 'Ürün $barcode',
      brandId: 1,
      brand: 'Marka',
      categoryId: 1,
      category: 'Kategori',
      priceKurus: price,
      vatRate: 20,
    );

class _Repository extends FakeProductRepository {
  _Repository(this.products);

  final List<Product> products;
  final requests = <(List<String>, String?)>[];
  Object? error;

  @override
  Future<List<Product>> getByBarcodes(Iterable<String> barcodes,
      {String? customerId}) async {
    requests.add((barcodes.toList(), customerId));
    if (error case final e?) throw e;
    return [
      for (final p in products)
        if (barcodes.contains(p.barcode))
          _product(p.barcode, price: customerId == null ? 1000 : 700),
    ];
  }
}

void main() {
  final customer = StateProvider<String?>((ref) => null);

  ProviderContainer containerFor(_Repository repository) {
    final container = ProviderContainer(overrides: [
      productRepositoryProvider.overrideWithValue(repository),
      catalogSessionProvider.overrideWithValue(1),
      pricingCustomerIdProvider.overrideWith((ref) => ref.watch(customer)),
    ]);
    addTearDown(container.dispose);
    return container;
  }

  Future<Product?> read(ProviderContainer container, String barcode) {
    container.listen(scannedProductProvider(barcode), (_, __) {});
    return container.read(scannedProductProvider(barcode).future);
  }

  test('urun bulunur; olmayan barkod null', () async {
    final container = containerFor(_Repository([_product('8690000000012')]));
    expect((await read(container, '8690000000012'))?.barcode, '8690000000012');
    expect(await read(container, '96385074'), isNull);
  });

  test('UPC-A iki yazimla tek istekte aranir, birebir eslesen kazanir',
      () async {
    final repository = _Repository([_product('0036000291452')]);
    final container = containerFor(repository);
    expect((await read(container, '036000291452'))?.barcode, '0036000291452');
    expect(repository.requests, hasLength(1));

    final both = containerFor(
        _Repository([_product('0036000291452'), _product('036000291452')]));
    expect((await read(both, '036000291452'))?.barcode, '036000291452');
  });

  test('musteri degisince fiyat yeniden istenir', () async {
    final repository = _Repository([_product('8690000000012')]);
    final container = containerFor(repository);
    expect((await read(container, '8690000000012'))?.priceKurus, 1000);

    container.read(customer.notifier).state = '7';
    expect((await read(container, '8690000000012'))?.priceKurus, 700);
    expect(repository.requests.last.$2, '7');
  });

  test('baglanti hatasi "bulunamadi" sayilmaz, yeniden denenebilir', () async {
    final repository = _Repository([_product('8690000000012')])
      ..error = Exception('ağ');
    final container = containerFor(repository);
    await expectLater(read(container, '8690000000012'), throwsException);

    repository.error = null;
    container.invalidate(scannedProductProvider('8690000000012'));
    expect(await read(container, '8690000000012'), isNotNull);
  });
}
