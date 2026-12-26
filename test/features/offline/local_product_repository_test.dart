import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/database/app_database.dart';
import 'package:katalog_siparis/core/network/offline_fallback.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/data/offline_product_repository.dart';
import 'package:katalog_siparis/features/catalog/domain/price_source.dart';
import 'package:katalog_siparis/features/catalog/domain/product.dart';
import 'package:katalog_siparis/features/catalog/domain/product_query.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/offline/data/catalog_download.dart';

import '../../helpers/auth_overrides.dart';
import '../../helpers/offline_overrides.dart';

/// Cihazdaki depo, ayni sorguda sahte (sunucuyu taklit eden) depoyla ayni
/// sonucu vermeli.
void main() {
  late AppDatabase db;
  final server = FakeProductRepository();
  final customers = [
    for (final c in FakeCustomerRepository.sampleCustomers) c.customer,
  ];
  final rep = demoUser(UserRole.salesRep);

  setUp(() async {
    db = memoryDatabase();
    final snapshot = await CatalogDownload(
      products: server,
      customers: FakeCustomerRepository(),
      offlineCustomers: RepositoryOfflineCustomerSource(server, customers),
    ).fetch(rep);
    await writeSnapshot(db, snapshot,
        userId: rep.id, syncedAt: DateTime.utc(2026, 12, 26));
  });
  tearDown(() => db.close());

  LocalProductRepository local([UserRole role = UserRole.salesRep]) =>
      LocalProductRepository(db, currentUser: () => demoUser(role));

  List<Object?> facts(Product p) => [
        p.barcode,
        p.name,
        p.brand,
        p.category,
        p.priceKurus,
        p.priceSource,
        p.vatRate,
        p.unitsPerCase,
        p.imageUrl,
      ];

  test('arama, filtre, siralama, sayfa ve musteri fiyati ayni', () async {
    final brands = await server.getBrands();
    final categories = await server.getCategories();
    final some = (await server.getProducts(const ProductQuery())).items;
    final searches = [
      '',
      some.first.name.toUpperCase(),
      some.last.name.substring(0, 3),
      brands.first.name,
      some.first.barcode.substring(0, 9),
      '%',
      'yokboyleurun',
    ];
    var compared = 0;
    for (final customerId in [null, ...customers.map((c) => c.id)]) {
      for (final sort in ProductSort.values) {
        for (final (search, brand, category) in [
          for (final s in searches) (s, null, null),
          for (final b in brands) ('', b.id, null),
          for (final c in categories) ('', null, c.id),
        ]) {
          for (final page in [1, 2]) {
            final query = ProductQuery(
              search: search,
              brandId: brand,
              categoryId: category,
              sort: sort,
              customerId: customerId,
              page: page,
              pageSize: 7,
            );
            final expected = await server.getProducts(query);
            final actual = await local().getProducts(query);
            final reason = '$customerId $sort "$search" $brand $category $page';
            expect(actual.items.map(facts), expected.items.map(facts),
                reason: reason);
            expect(actual.totalCount, expected.totalCount, reason: reason);
            compared += expected.items.length;
          }
        }
      }
    }
    expect(compared, greaterThan(100));
  });

  test('ozel ve liste fiyati gercekten karsilastirildi', () async {
    final sources = {
      for (final c in customers)
        for (final p in (await local()
                .getProducts(ProductQuery(customerId: c.id, pageSize: 100)))
            .items)
          p.priceSource,
    };
    expect(sources, containsAll(PriceSource.values));
  });

  test('fiyati inmemis musteride genel fiyat gosterilmez', () async {
    await expectLater(
      local().getProducts(const ProductQuery(customerId: 'baska')),
      throwsA(isA<OfflineDataException>()),
    );
    await expectLater(
      local().getByBarcodes(['1'], customerId: 'baska'),
      throwsA(isA<OfflineDataException>()),
    );
  });

  test('bayide istenen musteri yok sayilir (sunucudaki gibi)', () async {
    final page = await local(UserRole.dealer)
        .getProducts(const ProductQuery(customerId: 'baska'));
    expect(page.items, isNotEmpty);
  });

  test('barkodla bulma ve bulunamayan barkod', () async {
    final product = (await server.getProducts(const ProductQuery())).items[3];
    expect((await local().getByBarcode(product.barcode))?.name, product.name);
    expect(await local().getByBarcode('0000000000000'), isNull);
  });

  test('marka ve kategoriler ayni sirada', () async {
    expect((await local().getBrands()).map((b) => b.name),
        (await server.getBrands()).map((b) => b.name));
    expect((await local().getCategories()).map((c) => (c.id, c.parentId)),
        (await server.getCategories()).map((c) => (c.id, c.parentId)));
  });
}
