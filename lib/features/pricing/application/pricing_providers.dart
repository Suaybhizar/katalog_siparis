import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../../customers/application/customer_admin_providers.dart';
import '../data/api_pricing_repository.dart';
import '../data/fake_pricing_repository.dart';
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

/// Yuklenmis kalem sayfalari.
class PriceListItemsState {
  const PriceListItemsState({
    required this.items,
    required this.page,
    required this.totalCount,
    required this.hasMore,
    this.loadingMore = false,
    this.loadMoreError,
  });

  factory PriceListItemsState.first(PricingPage<PriceListItem> page) =>
      PriceListItemsState(
        items: page.items,
        page: page.page,
        totalCount: page.totalCount,
        hasMore: page.hasMore,
      );

  final List<PriceListItem> items;
  final int page;
  final int totalCount;
  final bool hasMore;
  final bool loadingMore;

  /// Sonraki sayfa yuklenemediyse; liste yerinde kalir, altta "Tekrar dene".
  final Object? loadMoreError;

  PriceListItemsState copyWith({bool? loadingMore, Object? loadMoreError}) =>
      PriceListItemsState(
        items: items,
        page: page,
        totalCount: totalCount,
        hasMore: hasMore,
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreError: loadMoreError,
      );

  /// Sonraki sayfayi ekler; arada veri degistiyse tekrar eden urun atlanir.
  PriceListItemsState append(PricingPage<PriceListItem> next) {
    final seen = {for (final i in items) i.productId};
    return PriceListItemsState(
      items: [...items, ...next.items.where((i) => seen.add(i.productId))],
      page: next.page,
      totalCount: next.totalCount,
      hasMore: next.hasMore,
    );
  }
}

/// Bir listenin sayfali kalemleri. Arama degisince ilk sayfa yeniden
/// yuklenir; eski isteklerin yaniti atilir.
class PriceListItemsController
    extends AutoDisposeFamilyAsyncNotifier<PriceListItemsState, int> {
  int _generation = 0;

  Future<PricingPage<PriceListItem>> _load(int page) =>
      ref.read(pricingRepositoryProvider).getItems(
            arg,
            search: ref.read(priceListItemSearchProvider(arg)).trim(),
            page: page,
          );

  @override
  Future<PriceListItemsState> build(int arg) async {
    _generation++;
    ref.watch(pricingRepositoryProvider);
    ref.watch(priceListItemSearchProvider(arg));
    return PriceListItemsState.first(await _load(1));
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
      final next = await _load(current.page + 1);
      if (generation != _generation) return;
      state = AsyncData(current.append(next));
    } catch (error) {
      if (generation != _generation) return;
      state = AsyncData(current.copyWith(loadMoreError: error));
    }
  }
}

final priceListItemsProvider = AsyncNotifierProvider.autoDispose
    .family<PriceListItemsController, PriceListItemsState, int>(
        PriceListItemsController.new);

/// Fiyat girilecek urun aramasi.
final productOptionSearchProvider =
    FutureProvider.autoDispose.family<List<ProductOption>, String>((ref, term) {
  return ref.watch(pricingRepositoryProvider).searchProducts(term);
});

/// Ekleme, guncelleme ve silme. Basarili islemden sonra ilgili listeler
/// tazelenir (musteri formundaki liste secici dahil). Hatalar cagirana
/// oldugu gibi iletilir (409/400 ekranda ayrica ele alinir).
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

  void _refreshItems(int listId) {
    _ref.invalidate(priceListItemsProvider(listId));
    // Urun sayisi listede ve ayrintida gorunur.
    _refreshLists();
    _ref.invalidate(priceListProvider(listId));
  }

  void _refreshLists() {
    _ref.invalidate(priceListsProvider);
    _ref.invalidate(priceListOptionsProvider);
  }
}

final pricingActionsProvider = Provider<PricingActions>(PricingActions.new);
