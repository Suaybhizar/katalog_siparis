import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/text/turkish_text.dart';
import '../../auth/domain/auth_session.dart';
import '../../auth/domain/user_role.dart';
import '../../catalog/domain/catalog_filters.dart';
import '../../catalog/domain/product.dart';
import '../../catalog/domain/product_query.dart';
import '../../catalog/domain/product_repository.dart';
import '../../customers/application/customer_providers.dart'
    show findOwnCustomer;
import '../../customers/domain/customer_repository.dart';
import '../domain/offline_customer.dart';

/// Indirilen verinin tamami; yazilmadan once bellekte toplanir.
class CatalogSnapshot {
  const CatalogSnapshot({
    required this.products,
    required this.brands,
    required this.categories,
    required this.customers,
  });

  final List<Product> products;
  final List<Brand> brands;
  final List<Category> categories;
  final List<OfflineCustomer> customers;
}

/// Katalogu sunucudan indirir ve tek islemde cihaza yazar (D-050).
class CatalogDownload {
  CatalogDownload({
    required ProductRepository products,
    required CustomerRepository customers,
    required OfflineCustomerSource offlineCustomers,
  })  : _products = products,
        _customers = customers,
        _offlineCustomers = offlineCustomers;

  final ProductRepository _products;
  final CustomerRepository _customers;
  final OfflineCustomerSource _offlineCustomers;

  Future<CatalogSnapshot> fetch(AppUser user) async => CatalogSnapshot(
        products: await _allProducts(),
        brands: await _products.getBrands(),
        categories: await _products.getCategories(),
        customers: await _customersOf(user),
      );

  /// Sayfalar arasinda urun eklenir veya silinirse bir urun atlanabilir;
  /// sayi tutmazsa bir kez bastan denenir.
  Future<List<Product>> _allProducts() async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final byBarcode = <String, Product>{};
      for (var page = 1;; page++) {
        final result = await _products.getProducts(
            ProductQuery(page: page, pageSize: ProductQuery.maxPageSize));
        for (final product in result.items) {
          byBarcode[product.barcode] = product;
        }
        if (result.hasMore && result.items.isNotEmpty) continue;
        if (byBarcode.length == result.totalCount) {
          return byBarcode.values.toList();
        }
        break;
      }
    }
    throw StateError('Katalog indirilirken değişti.');
  }

  /// Temsilci: atanmis musteriler ve fiyatlari. Bayi: kendi kaydi (fiyatlari
  /// urunlerde). Admin ve Personel: musteri indirilmez.
  Future<List<OfflineCustomer>> _customersOf(AppUser user) async {
    if (user.role == UserRole.salesRep) return _offlineCustomers.getAll();
    if (!user.role.isDealer || user.customerId == null) return const [];
    final own = await findOwnCustomer(_customers, user.customerId!);
    return [
      if (own != null)
        OfflineCustomer(
            id: own.id, code: own.code, name: own.name, city: own.city),
    ];
  }
}

/// Eskisinin yerine tek islemde yazar; hata olursa eski veri kalir.
Future<void> writeSnapshot(
  AppDatabase db,
  CatalogSnapshot snapshot, {
  required int userId,
  required DateTime syncedAt,
}) {
  final products = [...snapshot.products]..sort((a, b) {
      final c = compareTurkish(a.name, b.name);
      return c != 0 ? c : a.barcode.compareTo(b.barcode);
    });
  final customers = [...snapshot.customers]
    ..sort((a, b) => compareTurkish(a.name, b.name));

  return db.transaction(() async {
    await db.clearOfflineData();
    await db.batch((batch) {
      batch.insertAll(db.offlineProducts, [
        for (final (i, p) in products.indexed)
          OfflineProductsCompanion.insert(
            barcode: p.barcode,
            name: p.name,
            brandId: p.brandId,
            brand: p.brand,
            categoryId: p.categoryId,
            category: p.category,
            priceKurus: p.priceKurus,
            priceSource: p.priceSource.name,
            basePriceKurus: Value(p.basePriceKurus),
            vatRate: p.vatRate,
            unitsPerCase: Value(p.unitsPerCase),
            imageUrl: Value(p.imageUrl),
            thumbnailUrl: Value(p.thumbnailUrl),
            nameSearch: normalizeForSearch(p.name),
            brandSearch: normalizeForSearch(p.brand),
            nameOrder: i,
          ),
      ]);
      batch.insertAll(db.offlineBrands, [
        for (final (i, b) in snapshot.brands.indexed)
          OfflineBrandsCompanion.insert(
              id: Value(b.id), name: b.name, position: i),
      ]);
      batch.insertAll(db.offlineCategories, [
        for (final (i, c) in snapshot.categories.indexed)
          OfflineCategoriesCompanion.insert(
            id: Value(c.id),
            name: c.name,
            parentId: Value(c.parentId),
            sortOrder: c.sortOrder,
            position: i,
          ),
      ]);
      batch.insertAll(db.offlineCustomers, [
        for (final (i, c) in customers.indexed)
          OfflineCustomersCompanion.insert(
            id: c.id,
            code: c.code,
            name: c.name,
            city: Value(c.city),
            position: i,
          ),
      ]);
      for (final c in customers) {
        batch.insertAll(db.offlineCustomerPrices, [
          for (final p in c.prices)
            OfflineCustomerPricesCompanion.insert(
              customerId: c.id,
              barcode: p.barcode,
              priceKurus: p.priceKurus,
              priceSource: p.source.name,
            ),
        ]);
      }
      batch.insert(
        db.offlineSync,
        OfflineSyncCompanion.insert(
            id: const Value(1), userId: userId, syncedAt: syncedAt),
      );
    });
  });
}
