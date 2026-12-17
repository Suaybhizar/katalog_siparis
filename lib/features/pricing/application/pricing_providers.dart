import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../customers/application/customer_admin_providers.dart';
import '../data/api_pricing_repository.dart';
import '../data/fake_pricing_repository.dart';
import '../domain/customer_price.dart';
import '../domain/price_list.dart';
import '../domain/pricing_repository.dart';

/// Fiyat listesi yonetimi (yalnizca admin). Arayuzdeki rol kontrolu gorunum
/// icindir; sunucu admin olmayana 403 doner.
final pricingRepositoryProvider = Provider<PricingRepository>((ref) {
  if (Env.useFakeApi) return FakePricingRepository();
  return ApiPricingRepository(ref.watch(dioProvider));
});

/// Tum listeler (varsayilan once).
final priceListsProvider = FutureProvider.autoDispose<List<PriceList>>((ref) {
  return ref.watch(pricingRepositoryProvider).getPriceLists();
});

final priceListProvider =
    FutureProvider.autoDispose.family<PriceList, int>((ref, id) {
  return ref.watch(pricingRepositoryProvider).getPriceList(id);
});

/// Liste kalemlerinde arama metni (liste basina).
final priceListItemSearchProvider =
    StateProvider.autoDispose.family<String, int>((ref, listId) => '');

/// Yuklenmis sayfalar (liste kalemleri, musteri fiyatlari).
class PagedState<T> {
  const PagedState({
    required this.items,
    required this.page,
    required this.totalCount,
    required this.hasMore,
    this.loadingMore = false,
    this.loadMoreError,
  });

  factory PagedState.first(PricingPage<T> page) => PagedState(
        items: page.items,
        page: page.page,
        totalCount: page.totalCount,
        hasMore: page.hasMore,
      );

  final List<T> items;
  final int page;
  final int totalCount;
  final bool hasMore;
  final bool loadingMore;

  /// Sonraki sayfa yuklenemediyse; liste yerinde kalir, altta "Tekrar dene".
  final Object? loadMoreError;

  PagedState<T> copyWith({bool? loadingMore, Object? loadMoreError}) =>
      PagedState(
        items: items,
        page: page,
        totalCount: totalCount,
        hasMore: hasMore,
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreError: loadMoreError,
      );

  /// Sonraki sayfayi ekler; arada veri degistiyse tekrar eden oge atlanir.
  PagedState<T> append(PricingPage<T> next, Object Function(T) keyOf) {
    final seen = {for (final i in items) keyOf(i)};
    return PagedState(
      items: [...items, ...next.items.where((i) => seen.add(keyOf(i)))],
      page: next.page,
      totalCount: next.totalCount,
      hasMore: next.hasMore,
    );
  }
}

typedef PriceListItemsState = PagedState<PriceListItem>;
typedef CustomerPricesState = PagedState<CustomerPrice>;

/// Sayfali liste (sonsuz kaydirma). [watchInputs]'taki arama degisince ilk
/// sayfa yeniden yuklenir; eski isteklerin yaniti atilir.
abstract class PagedController<T, A>
    extends AutoDisposeFamilyAsyncNotifier<PagedState<T>, A> {
  int _generation = 0;

  Future<PricingPage<T>> load(int page);

  /// Degisince listeyi bastan yukleyen girdiler (repository, arama).
  void watchInputs();

  Object keyOf(T item);

  @override
  Future<PagedState<T>> build(A arg) async {
    _generation++;
    watchInputs();
    return PagedState.first(await load(1));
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
    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final next = await load(current.page + 1);
      if (generation != _generation) return;
      state = AsyncData(current.append(next, keyOf));
    } catch (error) {
      if (generation != _generation) return;
      state = AsyncData(current.copyWith(loadMoreError: error));
    }
  }
}

/// Bir listenin sayfali kalemleri.
class PriceListItemsController extends PagedController<PriceListItem, int> {
  @override
  void watchInputs() {
    ref.watch(pricingRepositoryProvider);
    ref.watch(priceListItemSearchProvider(arg));
  }

  @override
  Future<PricingPage<PriceListItem>> load(int page) =>
      ref.read(pricingRepositoryProvider).getItems(
            arg,
            search: ref.read(priceListItemSearchProvider(arg)).trim(),
            page: page,
          );

  @override
  Object keyOf(PriceListItem item) => item.productId;
}

final priceListItemsProvider = AsyncNotifierProvider.autoDispose
    .family<PriceListItemsController, PriceListItemsState, int>(
        PriceListItemsController.new);

/// Musteriye ozel fiyatlarda arama metni (musteri basina).
final customerPriceSearchProvider =
    StateProvider.autoDispose.family<String, String>((ref, customerId) => '');

/// Bir musterinin sayfali ozel fiyatlari.
class CustomerPricesController extends PagedController<CustomerPrice, String> {
  @override
  void watchInputs() {
    ref.watch(pricingRepositoryProvider);
    ref.watch(customerPriceSearchProvider(arg));
  }

  @override
  Future<PricingPage<CustomerPrice>> load(int page) =>
      ref.read(pricingRepositoryProvider).getCustomerPrices(
            arg,
            search: ref.read(customerPriceSearchProvider(arg)).trim(),
            page: page,
          );

  @override
  Object keyOf(CustomerPrice item) => item.productId;
}

final customerPricesProvider = AsyncNotifierProvider.autoDispose
    .family<CustomerPricesController, CustomerPricesState, String>(
        CustomerPricesController.new);

/// Fiyat girilecek urun aramasi.
final productOptionSearchProvider =
    FutureProvider.autoDispose.family<List<ProductOption>, String>((ref, term) {
  return ref.watch(pricingRepositoryProvider).searchProducts(term);
});

/// Ekleme, guncelleme ve silme. Basarili islemden sonra ilgili listeler
/// tazelenir (musteri formundaki liste secici ve katalog fiyatlari dahil).
/// Hatalar cagirana oldugu gibi iletilir (409/400 ekranda ayrica ele alinir).
class PricingActions {
  PricingActions(this._ref);

  final Ref _ref;

  PricingRepository get _repository => _ref.read(pricingRepositoryProvider);

  Future<PriceList> saveList(PriceListDraft draft,
      {PriceList? existing}) async {
    final saved = existing == null
        ? await _repository.createPriceList(draft)
        : await _repository.updatePriceList(existing.id, draft,
            rowVersion: existing.rowVersion);
    _refreshLists();
    // Varsayilan degistiyse baska listelerin ayrintisi da eskidi.
    _ref.invalidate(priceListProvider);
    return saved;
  }

  Future<void> deleteList(int id) async {
    await _repository.deletePriceList(id);
    _refreshLists();
    _ref.invalidate(priceListProvider(id));
  }

  Future<PriceListItem> saveItem(
    int listId,
    int productId,
    int priceKurus,
  ) async {
    final item = await _repository.upsertItem(listId, productId, priceKurus);
    _refreshItems(listId);
    return item;
  }

  Future<void> deleteItem(int listId, int productId) async {
    await _repository.deleteItem(listId, productId);
    _refreshItems(listId);
  }

  Future<CustomerPrice> saveCustomerPrice(
    String customerId,
    int productId,
    int priceKurus,
  ) async {
    final price = await _repository.upsertCustomerPrice(
        customerId, productId, priceKurus);
    _ref.invalidate(customerPricesProvider(customerId));
    _refreshCatalog();
    return price;
  }

  Future<void> deleteCustomerPrice(String customerId, int productId) async {
    await _repository.deleteCustomerPrice(customerId, productId);
    _ref.invalidate(customerPricesProvider(customerId));
    _refreshCatalog();
  }

  void _refreshItems(int listId) {
    _ref.invalidate(priceListItemsProvider(listId));
    // Urun sayisi listede ve ayrintida gorunur.
    _refreshLists();
    _ref.invalidate(priceListProvider(listId));
  }

  void _refreshLists() {
    _ref.invalidate(priceListsProvider);
    _ref.invalidate(priceListOptionsProvider);
    _refreshCatalog();
  }

  /// Katalogdaki fiyatlar sunucuda cozulur (D-032); yonetimde degisen
  /// fiyat katalogda eski kalmasin.
  void _refreshCatalog() {
    _ref.invalidate(catalogProvider);
    _ref.invalidate(productByBarcodeProvider);
  }
}

final pricingActionsProvider = Provider<PricingActions>(PricingActions.new);
