import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/database/app_database_provider.dart';
import '../../../core/database/offline_fallback_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/connection_status.dart';
import '../../auth/application/auth_controller.dart';
import '../../customers/application/customer_providers.dart';
import '../data/api_product_repository.dart';
import '../data/fake_catalog_store.dart';
import '../data/fake_product_repository.dart';
import '../data/offline_product_repository.dart';
import '../domain/catalog_filters.dart';
import '../domain/product.dart';
import '../domain/product_query.dart';
import '../domain/product_repository.dart';

/// Sahte modda katalog ve yonetim depolarinin ortak verisi.
final fakeCatalogStoreProvider =
    Provider<FakeCatalogStore>((ref) => FakeCatalogStore());

/// Sahte/gercek secimi tek yerde yapilir. Cihazdaki veriye hic bakmaz;
/// esitleme bunu kullanir.
final remoteProductRepositoryProvider = Provider<ProductRepository>((ref) {
  if (Env.useFakeApi) {
    return FakeProductRepository(store: ref.watch(fakeCatalogStoreProvider));
  }
  return ApiProductRepository(ref.watch(dioProvider));
});

/// Ekranlarin kullandigi depo: baglanti yoksa cihazdaki katalog (D-050).
/// Testlerde overrideWithValue ile baska bir repository verilebilir.
final productRepositoryProvider = Provider<ProductRepository>((ref) {
  final remote = ref.watch(remoteProductRepositoryProvider);
  final db = ref.watch(appDatabaseProvider);
  final fallback = ref.watch(offlineFallbackProvider);
  if (db == null || fallback == null) return remote;
  return OfflineFirstProductRepository(
    remote,
    LocalProductRepository(db,
        currentUser: () => ref.read(currentUserProvider)),
    fallback,
  );
});

/// Oturumdaki kullanicinin kimligi. Sunucu fiyati ve gorunen alanlari
/// kullaniciya gore cozer (bayi kendi fiyatini gorur); bu yuzden katalog
/// sonuclari kullaniciya ozeldir. Asagidaki saglayicilar bunu izler:
/// cikis/giris olunca sorgu ayni kalsa da onceki oturumun sonucu
/// gosterilmez, yeniden istenir. Token yenilenmesi (ayni kimlik) istek
/// gondermez.
final catalogSessionProvider = Provider<int?>((ref) {
  return ref.watch(currentUserProvider.select((u) => u?.id));
});

/// Fiyatlarin cozulecegi musteri: secili musteri. Bayide sunucu bunu yok
/// sayar ve her zaman bayinin kendi musterisini kullanir.
final pricingCustomerIdProvider = Provider<String?>((ref) {
  return ref.watch(selectedCustomerProvider.select((c) => c?.id));
});

/// Aranan metin. Arama alani yazmayi 300 ms bekleyip buraya yazar
/// (her tusta sunucuya istek gitmesin).
final searchQueryProvider = StateProvider<String>((ref) => '');

final selectedCategoryProvider = StateProvider<int?>((ref) => null);

final selectedBrandProvider = StateProvider<int?>((ref) => null);

final catalogSortProvider =
    StateProvider<ProductSort>((ref) => ProductSort.name);

extension ProductSortLabel on ProductSort {
  String get label => switch (this) {
        ProductSort.name => 'Ada göre (A-Z)',
        ProductSort.priceAsc => 'Fiyat: artan',
        ProductSort.priceDesc => 'Fiyat: azalan',
      };
}

/// Filtrelerin hepsi temizlenir (bos sonuc ekranindaki dugme).
void clearCatalogFilters(WidgetRef ref) {
  ref.read(searchQueryProvider.notifier).state = '';
  ref.read(selectedCategoryProvider.notifier).state = null;
  ref.read(selectedBrandProvider.notifier).state = null;
}

/// Ilk sayfanin sorgusu; filtrelerden biri degisince liste bastan yuklenir.
final catalogQueryProvider = Provider<ProductQuery>((ref) {
  return ProductQuery(
    search: ref.watch(searchQueryProvider).trim(),
    categoryId: ref.watch(selectedCategoryProvider),
    brandId: ref.watch(selectedBrandProvider),
    sort: ref.watch(catalogSortProvider),
    customerId: ref.watch(pricingCustomerIdProvider),
  );
});

/// Yuklenmis sayfalar.
class CatalogState {
  const CatalogState({
    required this.items,
    required this.page,
    required this.totalCount,
    required this.hasMore,
    this.loadingMore = false,
    this.loadMoreError,
  });

  factory CatalogState.first(ProductPage page) => CatalogState(
        items: page.items,
        page: page.page,
        totalCount: page.totalCount,
        hasMore: page.hasMore,
      );

  final List<Product> items;
  final int page;
  final int totalCount;
  final bool hasMore;
  final bool loadingMore;

  /// Sonraki sayfa yuklenemediyse; liste yerinde kalir, altta "Tekrar dene".
  final Object? loadMoreError;

  CatalogState copyWith({bool? loadingMore, Object? loadMoreError}) =>
      CatalogState(
        items: items,
        page: page,
        totalCount: totalCount,
        hasMore: hasMore,
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreError: loadMoreError,
      );

  /// Sonraki sayfayi ekler. Arada veri degistiyse tekrar eden urun atlanir.
  CatalogState append(ProductPage next) {
    final seen = {for (final p in items) p.barcode};
    return CatalogState(
      items: [...items, ...next.items.where((p) => seen.add(p.barcode))],
      page: next.page,
      totalCount: next.totalCount,
      hasMore: next.hasMore,
    );
  }
}

/// Sayfali katalog (sonsuz kaydirma). Filtre veya musteri degisince build
/// yeniden calisir ve ilk sayfa yuklenir; eski isteklerin yaniti atilir.
class CatalogController extends AsyncNotifier<CatalogState> {
  /// Her build'de artar; geciken loadMore yaniti eski sorguya aitse atilir.
  int _generation = 0;

  @override
  Future<CatalogState> build() async {
    _generation++;
    ref.watch(catalogSessionProvider);
    // Baglanti gelince veya gidince bastan: sunucunun ve cihazin sayfalari
    // ayni listede karismasin.
    ref.watch(connectionProvider);
    final query = ref.watch(catalogQueryProvider);
    final page = await ref.watch(productRepositoryProvider).getProducts(query);
    return CatalogState.first(page);
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null ||
        state.isLoading ||
        !current.hasMore ||
        current.loadingMore) {
      return;
    }

    final generation = _generation;
    final query =
        ref.read(catalogQueryProvider).copyWith(page: current.page + 1);
    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final next = await ref.read(productRepositoryProvider).getProducts(query);
      if (generation != _generation) return;
      state = AsyncData(current.append(next));
    } catch (error) {
      if (generation != _generation) return;
      state = AsyncData(current.copyWith(loadMoreError: error));
    }
  }
}

final catalogProvider = AsyncNotifierProvider<CatalogController, CatalogState>(
    CatalogController.new);

/// Kategoriler API'den; ust kategori ardindan alt kategorileri gelecek
/// sekilde siralanir (alt kategori girintili gosterilir).
final categoriesProvider = FutureProvider<List<Category>>((ref) async {
  ref.watch(connectionProvider);
  ref.watch(catalogSessionProvider);
  final all = await ref.watch(productRepositoryProvider).getCategories();
  final ordered = <Category>[];
  void addWithChildren(int? parentId) {
    for (final c in all.where((c) => c.parentId == parentId)) {
      ordered.add(c);
      addWithChildren(c.id);
    }
  }

  addWithChildren(null);
  // Ust kategorisi listede olmayan (bozuk veri) kategoriler de gorunsun.
  ordered.addAll(all.where((c) => !ordered.contains(c)));
  return ordered;
});

final brandsProvider = FutureProvider<List<Brand>>((ref) {
  ref.watch(connectionProvider);
  ref.watch(catalogSessionProvider);
  return ref.watch(productRepositoryProvider).getBrands();
});

/// Detay ekrani icin tek urun, secili musterinin fiyatiyla. Ekran kapaninca
/// bellekten atilir.
final productByBarcodeProvider =
    FutureProvider.autoDispose.family<Product?, String>((ref, barcode) {
  ref.watch(connectionProvider);
  ref.watch(catalogSessionProvider);
  final customerId = ref.watch(pricingCustomerIdProvider);
  return ref
      .watch(productRepositoryProvider)
      .getByBarcode(barcode, customerId: customerId);
});

/// Gorsel yukleme eylemi. autoDispose degil: ekran yukleme bitmeden kapansa
/// da katalog yenilenir.
class ProductImageUploader {
  ProductImageUploader(this._ref);

  final Ref _ref;

  Future<void> upload(String barcode, Uint8List bytes) async {
    await _ref.read(productRepositoryProvider).uploadImage(barcode, bytes);
    _ref.invalidate(catalogProvider);
    _ref.invalidate(productByBarcodeProvider(barcode));
  }
}

final productImageUploaderProvider =
    Provider<ProductImageUploader>(ProductImageUploader.new);
