import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/domain/catalog_filters.dart';
import 'package:katalog_siparis/features/catalog/domain/product.dart';
import 'package:katalog_siparis/features/catalog/domain/product_query.dart';
import 'package:katalog_siparis/features/catalog/domain/product_repository.dart';

/// Testlere ozel, kucuk ve sabit bir urun listesi.
/// FakeProductRepository'deki ornek veri degisse bile bu testler bozulmaz.
class _TestProductRepository implements ProductRepository {
  const _TestProductRepository(this.products);

  final List<Product> products;

  @override
  Future<ProductPage> getProducts(ProductQuery query) async => ProductPage(
        items: products,
        page: 1,
        pageSize: query.pageSize,
        totalCount: products.length,
      );

  @override
  Future<Product?> getByBarcode(String barcode, {String? customerId}) async {
    for (final product in products) {
      if (product.barcode == barcode) return product;
    }
    return null;
  }

  @override
  Future<List<Product>> getByBarcodes(Iterable<String> barcodes,
          {String? customerId}) async =>
      products.where((p) => barcodes.contains(p.barcode)).toList();

  @override
  Future<List<Brand>> getBrands() async => const [];

  @override
  Future<List<Category>> getCategories() async => const [];
}

const _products = [
  Product(
    barcode: '8690000000011',
    name: 'Nemlendirici Yüz Kremi 50 ml',
    brandId: 1,
    brand: 'Marka A',
    categoryId: 1,
    category: 'Cilt Bakımı',
    priceKurus: 8990,
    vatRate: 20,
  ),
  Product(
    barcode: '8690000000042',
    name: 'Şampuan Onarıcı 400 ml',
    brandId: 3,
    brand: 'Marka C',
    categoryId: 2,
    category: 'Saç Bakımı',
    priceKurus: 5490,
    vatRate: 20,
  ),
  Product(
    barcode: '8690000000059',
    name: 'Saç Kremi 350 ml',
    brandId: 3,
    brand: 'Marka C',
    categoryId: 2,
    category: 'Saç Bakımı',
    priceKurus: 4990,
    vatRate: 20,
  ),
  Product(
    barcode: '8690000000066',
    name: 'Maskara Hacim Veren',
    brandId: 4,
    brand: 'Işıltı Kozmetik',
    categoryId: 3,
    category: 'Makyaj',
    priceKurus: 11900,
    vatRate: 20,
  ),
];

/// Sahte repository ile bir ProviderContainer kurar ve urunlerin
/// yuklenmesini bekler.
Future<ProviderContainer> _createContainer() async {
  final container = ProviderContainer(
    overrides: [
      productRepositoryProvider
          .overrideWithValue(const _TestProductRepository(_products)),
    ],
  );
  addTearDown(container.dispose);
  await container.read(productsProvider.future);
  return container;
}

List<String> _filteredBarcodes(ProviderContainer container) {
  final products = container.read(filteredProductsProvider).requireValue;
  return products.map((p) => p.barcode).toList();
}

void _search(ProviderContainer container, String query) {
  container.read(searchQueryProvider.notifier).state = query;
}

void main() {
  group('filteredProductsProvider', () {
    test('filtre yokken tum urunleri dondurur', () async {
      final container = await _createContainer();

      expect(_filteredBarcodes(container), hasLength(_products.length));
    });

    test('secili kategoriye gore filtreler', () async {
      final container = await _createContainer();
      container.read(selectedCategoryProvider.notifier).state = 'Saç Bakımı';

      expect(
        _filteredBarcodes(container),
        ['8690000000042', '8690000000059'],
      );
    });

    test('urun adinda buyuk/kucuk harf duyarsiz arar', () async {
      final container = await _createContainer();
      _search(container, 'MASKARA');

      expect(_filteredBarcodes(container), ['8690000000066']);
    });

    test('Turkce harfli urunu ASCII yazimla da bulur', () async {
      final container = await _createContainer();

      for (final query in [
        'şampuan',
        'sampuan',
        'ŞAMPUAN',
        'SAMPUAN ONARICI'
      ]) {
        _search(container, query);
        expect(_filteredBarcodes(container), ['8690000000042'],
            reason: 'arama: "$query"');
      }
    });

    test('buyuk I harfini Turkce kurala gore kucultur', () async {
      final container = await _createContainer();
      // "IŞILTI" dile duyarsiz toLowerCase ile "isilti" olur, Turkcede "ışıltı".
      _search(container, 'IŞILTI');

      expect(_filteredBarcodes(container), ['8690000000066']);
    });

    test('markaya gore arar', () async {
      final container = await _createContainer();
      _search(container, 'marka c');

      expect(
        _filteredBarcodes(container),
        ['8690000000042', '8690000000059'],
      );
    });

    test('barkodun bir parcasiyla arar', () async {
      final container = await _createContainer();
      _search(container, '0066');

      expect(_filteredBarcodes(container), ['8690000000066']);
    });

    test('fazla bosluklari yok sayar', () async {
      final container = await _createContainer();
      _search(container, '  saç   kremi  ');

      expect(_filteredBarcodes(container), ['8690000000059']);
    });

    test('kategori ve aramayi birlikte uygular', () async {
      final container = await _createContainer();
      container.read(selectedCategoryProvider.notifier).state = 'Saç Bakımı';
      _search(container, 'krem');

      // "Nemlendirici Yuz Kremi" de "krem" icerir ama kategorisi farkli.
      expect(_filteredBarcodes(container), ['8690000000059']);
    });

    test('eslesme yoksa bos liste dondurur', () async {
      final container = await _createContainer();
      _search(container, 'parfüm');

      expect(_filteredBarcodes(container), isEmpty);
    });
  });

  group('categoriesProvider', () {
    test('kategorileri tekrarsiz ve sirali dondurur', () async {
      final container = await _createContainer();

      expect(
        container.read(categoriesProvider),
        ['Cilt Bakımı', 'Makyaj', 'Saç Bakımı'],
      );
    });
  });

  group('productByBarcodeProvider', () {
    test('barkodla urunu getirir', () async {
      final container = await _createContainer();

      final product = await container
          .read(productByBarcodeProvider('8690000000059').future);

      expect(product?.name, 'Saç Kremi 350 ml');
    });

    test('bilinmeyen barkod icin null dondurur', () async {
      final container = await _createContainer();

      final product =
          await container.read(productByBarcodeProvider('0000').future);

      expect(product, isNull);
    });
  });
}
