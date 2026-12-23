import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/domain/auth_session.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_data.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/domain/catalog_filters.dart';
import 'package:katalog_siparis/features/catalog/domain/price_source.dart';
import 'package:katalog_siparis/features/catalog/domain/product.dart';
import 'package:katalog_siparis/features/catalog/domain/product_query.dart';
import 'package:katalog_siparis/features/catalog/domain/product_repository.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/domain/customer.dart';

/// Sahte repository'yi sarar: gelen sorgulari kaydeder, istenirse yaniti
/// bekletir veya hata verir (yaris ve hata durumlari icin).
class _RecordingRepository implements ProductRepository {
  final _inner = FakeProductRepository();
  final queries = <ProductQuery>[];
  Completer<void>? gate;
  Object? failNext;
  var brandCalls = 0;
  var categoryCalls = 0;
  var barcodeCalls = 0;

  @override
  Future<ProductPage> getProducts(ProductQuery query) async {
    queries.add(query);
    final g = gate;
    if (g != null) await g.future;
    final error = failNext;
    if (error != null) {
      failNext = null;
      throw error;
    }
    return _inner.getProducts(query);
  }

  @override
  Future<Product?> getByBarcode(String barcode, {String? customerId}) {
    barcodeCalls++;
    return _inner.getByBarcode(barcode, customerId: customerId);
  }

  @override
  Future<List<Product>> getByBarcodes(Iterable<String> barcodes,
          {String? customerId}) =>
      _inner.getByBarcodes(barcodes, customerId: customerId);

  @override
  Future<List<Brand>> getBrands() {
    brandCalls++;
    return _inner.getBrands();
  }

  @override
  Future<String> uploadImage(String barcode, Uint8List bytes) =>
      _inner.uploadImage(barcode, bytes);

  @override
  Future<List<Category>> getCategories() {
    categoryCalls++;
    return _inner.getCategories();
  }
}

const _admin =
    AppUser(id: 1, email: 'a@x', fullName: 'Yönetici', role: UserRole.admin);
const _dealer = AppUser(
    id: 4,
    email: 'b@x',
    fullName: 'Bayi',
    role: UserRole.dealer,
    customerId: 'C001');

/// Oturumdaki kullanici; testte giris/cikis bununla taklit edilir.
final _user = StateProvider<AppUser?>((ref) => _admin);

void main() {
  late _RecordingRepository repo;
  late ProviderContainer container;

  setUp(() {
    repo = _RecordingRepository();
    container = ProviderContainer(
      overrides: [
        productRepositoryProvider.overrideWithValue(repo),
        currentUserProvider.overrideWith((ref) => ref.watch(_user)),
      ],
    );
    addTearDown(container.dispose);
    // Saglayici okunmadikca dinlenmez; testte canli tutulur.
    container.listen(catalogProvider, (_, __) {});
  });

  Future<CatalogState> loaded() => container.read(catalogProvider.future);
  CatalogController controller() => container.read(catalogProvider.notifier);

  group('CatalogController', () {
    test('ilk sayfa 20 urun, devami var', () async {
      final state = await loaded();
      expect(state.items, hasLength(20));
      expect(state.totalCount, 30);
      expect(state.hasMore, isTrue);
      expect(repo.queries.single.page, 1);
    });

    test('loadMore sonraki sayfayi ekler; son sayfadan sonra istek gitmez',
        () async {
      await loaded();
      await controller().loadMore();

      final state = container.read(catalogProvider).requireValue;
      expect(state.items, hasLength(30));
      expect(state.items.map((p) => p.barcode).toSet(), hasLength(30));
      expect(state.hasMore, isFalse);

      await controller().loadMore();
      expect(repo.queries.map((q) => q.page), [1, 2]);
    });

    test('ayni anda iki loadMore tek istek gonderir', () async {
      await loaded();
      await Future.wait([controller().loadMore(), controller().loadMore()]);
      expect(repo.queries.map((q) => q.page), [1, 2]);
    });

    test('filtre degisince liste ilk sayfadan yeniden yuklenir', () async {
      await loaded();
      await controller().loadMore();

      container.read(selectedCategoryProvider.notifier).state = 3; // Makyaj
      final state = await loaded();

      expect(repo.queries.last.page, 1);
      expect(repo.queries.last.categoryId, 3);
      expect(state.items.every((p) => p.categoryId == 3), isTrue);
      expect(state.totalCount, 7);
    });

    test('arama, marka ve siralama sorguya gider; arama kirpilir', () async {
      container.read(searchQueryProvider.notifier).state = '  sampuan ';
      container.read(selectedBrandProvider.notifier).state = 3;
      container.read(catalogSortProvider.notifier).state =
          ProductSort.priceDesc;
      final state = await loaded();

      final query = repo.queries.last;
      expect(query.search, 'sampuan');
      expect(query.brandId, 3);
      expect(query.sort, ProductSort.priceDesc);
      expect(state.items.map((p) => p.name),
          ['Şampuan Kepeğe Karşı 400 ml', 'Şampuan Onarıcı 400 ml']);
    });

    test('musteri degisince liste o musterinin fiyatiyla yeniden gelir',
        () async {
      container.read(searchQueryProvider.notifier).state = 'nemlendirici';
      expect((await loaded()).items.single.priceKurus, 8990);

      container.read(selectedCustomerProvider.notifier).state = const Customer(
          id: 'C001', code: 'C001', name: 'Test', city: 'İstanbul');
      final product = (await loaded()).items.single;

      expect(repo.queries.last.customerId, 'C001');
      expect(product.priceKurus, 7500);
      expect(product.priceSource, PriceSource.special);
    });

    test('filtre degisirken geciken loadMore yaniti listeye eklenmez',
        () async {
      await loaded();
      repo.gate = Completer<void>();
      final pending = controller().loadMore(); // sayfa 2 bekliyor

      container.read(selectedCategoryProvider.notifier).state = 2;
      final newList = container.read(catalogProvider.future);
      repo.gate!.complete();
      await pending;
      final state = await newList;

      expect(state.items.every((p) => p.categoryId == 2), isTrue);
      expect(state.items, hasLength(state.totalCount));
    });

    test('sonraki sayfa hatasi listeyi korur, tekrar denenebilir', () async {
      await loaded();
      repo.failNext = Exception('ağ yok');
      await controller().loadMore();

      var state = container.read(catalogProvider).requireValue;
      expect(state.items, hasLength(20));
      expect(state.loadMoreError, isNotNull);
      expect(state.loadingMore, isFalse);

      await controller().loadMore();
      state = container.read(catalogProvider).requireValue;
      expect(state.items, hasLength(30));
      expect(state.loadMoreError, isNull);
    });

    test('ilk sayfa hatasi AsyncError olur', () async {
      repo.failNext = Exception('ağ yok');
      container.invalidate(catalogProvider);
      await expectLater(loaded(), throwsException);
    });
  });

  test('kategoriler: ust kategori ve hemen altinda alt kategorileri', () async {
    final names = (await container.read(categoriesProvider.future))
        .map((c) => c.name)
        .toList();
    expect(names, [
      'Cilt Bakımı',
      'Güneş Bakımı',
      'Saç Bakımı',
      'Makyaj',
      'Kişisel Bakım',
    ]);
  });

  test('urun detayi secili musterinin fiyatiyla gelir', () async {
    final barcode = FakeCatalogData.barcodeOf(1);
    container.read(selectedCustomerProvider.notifier).state = const Customer(
        id: 'C001', code: 'C001', name: 'Test', city: 'İstanbul');

    final product =
        await container.read(productByBarcodeProvider(barcode).future);

    expect(product?.priceKurus, 7500);
    expect(
        await container.read(productByBarcodeProvider('0000000000000').future),
        isNull);
  });

  group('gorsel yukleme', () {
    final barcode = FakeCatalogData.barcodeOf(1);

    Future<Product?> detail() =>
        container.read(productByBarcodeProvider(barcode).future);

    setUp(() async {
      container.listen(productByBarcodeProvider(barcode), (_, __) {});
      await loaded();
      await detail();
    });

    test('basarili yukleme katalog ve detayi yeniler', () async {
      await container
          .read(productImageUploaderProvider)
          .upload(barcode, Uint8List.fromList([0xFF, 0xD8, 0xFF, 0]));

      expect((await detail())?.imageUrl, startsWith('data:image/jpeg'));
      await loaded();
      expect(repo.queries, hasLength(2));
      expect(repo.barcodeCalls, 2);
    });

    test('hatali yukleme hatayi iletir, hicbir seyi yenilemez', () async {
      await expectLater(
        container
            .read(productImageUploaderProvider)
            .upload(barcode, Uint8List(0)),
        throwsA(isA<DioException>()),
      );
      await loaded();
      await detail();

      expect(repo.queries, hasLength(1));
      expect(repo.barcodeCalls, 1);
    });
  });

  group('kullanici degisince', () {
    // Fiyat ve gorunen alanlar kullaniciya gore cozulur (bayi kendi fiyatini
    // gorur). Ayni sorgu bile olsa onceki oturumun sonucu gosterilmemeli.
    test('katalog ayni sorguyla yeniden istenir', () async {
      await loaded();
      expect(repo.queries, hasLength(1));

      container.read(_user.notifier).state = _dealer;
      await loaded();

      expect(repo.queries, hasLength(2));
      expect(repo.queries.last, repo.queries.first);
    });

    test('marka ve kategoriler yeniden istenir', () async {
      container.listen(brandsProvider, (_, __) {});
      container.listen(categoriesProvider, (_, __) {});
      await container.read(brandsProvider.future);
      await container.read(categoriesProvider.future);

      container.read(_user.notifier).state = null;
      container.read(_user.notifier).state = _dealer;
      await container.read(brandsProvider.future);
      await container.read(categoriesProvider.future);

      expect(repo.brandCalls, 2);
      expect(repo.categoryCalls, 2);
    });

    test('urun detayi yeniden istenir', () async {
      final barcode = FakeCatalogData.barcodeOf(1);
      container.listen(productByBarcodeProvider(barcode), (_, __) {});
      await container.read(productByBarcodeProvider(barcode).future);

      container.read(_user.notifier).state = _dealer;
      await container.read(productByBarcodeProvider(barcode).future);

      expect(repo.barcodeCalls, 2);
    });

    test('ayni kullanicinin oturum bilgisi yenilenince istek gitmez', () async {
      await loaded();
      container.read(_user.notifier).state = const AppUser(
          id: 1, email: 'a@x', fullName: 'Yönetici', role: UserRole.admin);
      await loaded();
      expect(repo.queries, hasLength(1));
    });
  });
}
