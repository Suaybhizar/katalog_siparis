import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/paging/paged_result.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/domain/product_query.dart';
import 'package:katalog_siparis/features/customers/application/customer_admin_providers.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/customers/domain/customer_detail.dart';
import 'package:katalog_siparis/features/pricing/application/pricing_providers.dart';
import 'package:katalog_siparis/features/pricing/data/fake_pricing_repository.dart';
import 'package:katalog_siparis/features/pricing/domain/price_list.dart';

/// Musteri secicisindeki liste secenekleri kac kez yuklendi.
class _CountingCustomerRepository extends FakeCustomerRepository {
  int priceListLoads = 0;

  @override
  Future<List<LookupOption>> getPriceListOptions() {
    priceListLoads++;
    return super.getPriceListOptions();
  }
}

/// Kalem isteklerini kaydeder.
class _RecordingPricingRepository extends FakePricingRepository {
  final requests = <(String, int)>[];

  @override
  Future<PagedResult<PriceListItem>> getItems(
    int listId, {
    String search = '',
    int page = 1,
    int pageSize = 30,
  }) {
    requests.add((search, page));
    return super.getItems(listId, search: search, page: page, pageSize: 10);
  }
}

/// Katalog sayfa isteklerini sayar.
class _CountingProductRepository extends FakeProductRepository {
  int loads = 0;

  @override
  Future<ProductPage> getProducts(ProductQuery query) {
    loads++;
    return super.getProducts(query);
  }
}

void main() {
  late _RecordingPricingRepository repo;
  late _CountingCustomerRepository customers;
  late _CountingProductRepository products;
  late ProviderContainer container;

  setUp(() {
    products = _CountingProductRepository();
    repo = _RecordingPricingRepository();
    customers = _CountingCustomerRepository();
    container = ProviderContainer(overrides: [
      pricingRepositoryProvider.overrideWithValue(repo),
      customerRepositoryProvider.overrideWithValue(customers),
      productRepositoryProvider.overrideWithValue(products),
    ]);
  });
  tearDown(() => container.dispose());

  /// autoDispose saglayicilar test boyunca canli kalsin.
  void keepAlive(ProviderListenable<Object?> provider) =>
      container.listen(provider, (_, __) {}, fireImmediately: true);

  PricingActions actions() => container.read(pricingActionsProvider);

  test('liste kaydedilince listeler ve musteri secicisi yenilenir', () async {
    keepAlive(priceListsProvider);
    keepAlive(priceListOptionsProvider);
    expect(await container.read(priceListsProvider.future), hasLength(2));
    await container.read(priceListOptionsProvider.future);
    expect(customers.priceListLoads, 1);

    await actions().saveList(const PriceListDraft(name: 'Kampanya'));

    expect(await container.read(priceListsProvider.future), hasLength(3));
    await container.read(priceListOptionsProvider.future);
    expect(customers.priceListLoads, 2);
  });

  test('varsayilan degisince eski varsayilanin ayrintisi da yenilenir',
      () async {
    keepAlive(priceListProvider(1));
    expect(
        (await container.read(priceListProvider(1).future)).isDefault, isTrue);

    final bayi = await container.read(priceListProvider(2).future);
    await actions().saveList(
      const PriceListDraft(name: 'Bayi', isDefault: true),
      existing: bayi,
    );

    expect(
        (await container.read(priceListProvider(1).future)).isDefault, isFalse);
  });

  test('kalemler: arama ilk sayfadan yeniden yukler, loadMore ekler', () async {
    final provider = priceListItemsProvider(1);
    keepAlive(provider);
    var state = await container.read(provider.future);
    expect(
        (state.items.length, state.totalCount, state.hasMore), (10, 30, true));

    await container.read(provider.notifier).loadMore();
    state = container.read(provider).requireValue;
    expect((state.items.length, state.page), (20, 2));

    container.read(priceListItemSearchProvider(1).notifier).state = ' saç ';
    state = await container.read(provider.future);
    expect(repo.requests.last, ('saç', 1));
    expect(state.items, isNotEmpty);
    expect(
        state.items.map((i) => i.productName), everyElement(contains('Saç')));
  });

  test('fiyat kaydedilince kalemler ve urun sayisi yenilenir', () async {
    keepAlive(priceListItemsProvider(2));
    keepAlive(priceListProvider(2));
    await container.read(priceListItemsProvider(2).future);
    expect((await container.read(priceListProvider(2).future)).itemCount, 15);

    await actions().saveItem(2, 30, 4000);

    final items = await container.read(priceListItemsProvider(2).future);
    expect(items.totalCount, 16);
    expect((await container.read(priceListProvider(2).future)).itemCount, 16);

    await actions().deleteItem(2, 30);
    expect((await container.read(priceListItemsProvider(2).future)).totalCount,
        15);
  });

  test('silinemeyen liste hatasi cagirana iletilir', () async {
    await expectLater(actions().deleteList(1), throwsA(anything));
    expect(await container.read(priceListsProvider.future), hasLength(2));
  });

  test('ozel fiyat kaydedilince musteri fiyatlari ve katalog yenilenir',
      () async {
    keepAlive(customerPricesProvider('C004'));
    keepAlive(catalogProvider);
    await container.read(catalogProvider.future);
    expect(products.loads, 1);
    expect((await container.read(customerPricesProvider('C004').future)).items,
        isEmpty);

    await actions().saveCustomerPrice('C004', 3, 12000);

    final prices = await container.read(customerPricesProvider('C004').future);
    expect(prices.items.single.priceKurus, 12000);
    await container.read(catalogProvider.future);
    expect(products.loads, 2);

    await actions().deleteCustomerPrice('C004', 3);
    expect((await container.read(customerPricesProvider('C004').future)).items,
        isEmpty);
    await container.read(catalogProvider.future);
    expect(products.loads, 3);
  });

  test('musteri fiyatlarinda arama ilk sayfadan yeniden yukler', () async {
    final provider = customerPricesProvider('C001');
    keepAlive(provider);
    expect((await container.read(provider.future)).totalCount, 2);
    container.read(customerPriceSearchProvider('C001').notifier).state =
        'şampuan';
    final state = await container.read(provider.future);
    expect(state.items.single.productId, 4);
  });
}
