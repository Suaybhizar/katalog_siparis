import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/network/offline_fallback.dart';
import '../../../core/text/turkish_text.dart';
import '../../auth/domain/auth_session.dart';
import '../domain/catalog_filters.dart';
import '../domain/price_source.dart';
import '../domain/product.dart';
import '../domain/product_query.dart';
import '../domain/product_repository.dart';

/// Cihaza indirilmis katalog (yalnizca okuma). Fiyat onceligi burada
/// cozulmez (D-032): sunucunun cozdugu musteri fiyati varsa o, yoksa genel
/// fiyat gosterilir.
class LocalProductRepository implements ProductRepository {
  LocalProductRepository(this._db, {required AppUser? Function() currentUser})
      : _currentUser = currentUser;

  final AppDatabase _db;
  final AppUser? Function() _currentUser;

  static const missingCustomerMessage =
      'Bu müşterinin fiyatları cihazda yok. İnternete bağlanınca görünür.';

  $OfflineProductsTable get _p => _db.offlineProducts;
  $OfflineCustomerPricesTable get _cp => _db.offlineCustomerPrices;

  @override
  Future<ProductPage> getProducts(ProductQuery query) async {
    final customerId = await _priceCustomer(query.customerId);
    final filter = await _filter(query);

    final count = _p.barcode.count();
    final total = await (_db.selectOnly(_p)
          ..addColumns([count])
          ..where(filter))
        .map((row) => row.read(count)!)
        .getSingle();

    final price = coalesce([_cp.priceKurus, _p.priceKurus]);
    final select = _joined(customerId)
      ..where(filter)
      ..orderBy([
        if (query.sort == ProductSort.priceAsc) OrderingTerm.asc(price),
        if (query.sort == ProductSort.priceDesc) OrderingTerm.desc(price),
        OrderingTerm.asc(_p.nameOrder),
      ])
      ..limit(query.pageSize, offset: (query.page - 1) * query.pageSize);

    return ProductPage(
      items: await select.map(_toProduct).get(),
      page: query.page,
      pageSize: query.pageSize,
      totalCount: total,
    );
  }

  @override
  Future<Product?> getByBarcode(String barcode, {String? customerId}) async =>
      (await getByBarcodes([barcode], customerId: customerId)).firstOrNull;

  @override
  Future<List<Product>> getByBarcodes(
    Iterable<String> barcodes, {
    String? customerId,
  }) async {
    final select = _joined(await _priceCustomer(customerId))
      ..where(_p.barcode.isIn(barcodes))
      ..orderBy([OrderingTerm.asc(_p.nameOrder)]);
    return select.map(_toProduct).get();
  }

  @override
  Future<List<Brand>> getBrands() => (_db.select(_db.offlineBrands)
        ..orderBy([(b) => OrderingTerm.asc(b.position)]))
      .map((b) => Brand(id: b.id, name: b.name))
      .get();

  @override
  Future<List<Category>> getCategories() => (_db.select(_db.offlineCategories)
        ..orderBy([(c) => OrderingTerm.asc(c.position)]))
      .map((c) => Category(
            id: c.id,
            name: c.name,
            parentId: c.parentId,
            sortOrder: c.sortOrder,
          ))
      .get();

  @override
  Future<String> uploadImage(String barcode, Uint8List bytes) =>
      throw const OfflineDataException(
          'Görsel yüklemek için internet gerekir.');

  /// Bayinin katalogu zaten kendi fiyatiyla iner; sunucu gibi istenen
  /// musteriyi yok sayar. Fiyati inmemis musteri icin genel fiyat
  /// gosterilmez, hata verilir.
  Future<String?> _priceCustomer(String? requested) async {
    if (requested == null || (_currentUser()?.role.isDealer ?? false)) {
      return null;
    }
    final known = await (_db.select(_db.offlineCustomers)
          ..where((c) => c.id.equals(requested)))
        .getSingleOrNull();
    if (known == null) throw const OfflineDataException(missingCustomerMessage);
    return requested;
  }

  JoinedSelectStatement<HasResultSet, dynamic> _joined(String? customerId) =>
      _db.select(_p).join([
        leftOuterJoin(
          _cp,
          _cp.barcode.equalsExp(_p.barcode) &
              _cp.customerId.equals(customerId ?? ''),
        ),
      ]);

  Future<Expression<bool>> _filter(ProductQuery query) async {
    Expression<bool> filter = const Constant(true);
    if (query.brandId case final brandId?) {
      filter = filter & _p.brandId.equals(brandId);
    }
    if (query.categoryId case final categoryId?) {
      final ids = categoryWithDescendants(await getCategories(), categoryId);
      filter = filter & _p.categoryId.isIn(ids);
    }
    final term = normalizeForSearch(query.search);
    if (term.isNotEmpty) {
      // instr: % ve _ gibi LIKE karakterleri kacislanmak zorunda kalmaz.
      Expression<bool> contains(Expression<String> column) =>
          FunctionCallExpression<int>('instr', [column, Variable(term)])
              .isBiggerThanValue(0);
      var match = contains(_p.nameSearch) | contains(_p.brandSearch);
      if (RegExp(r'^\d+$').hasMatch(term)) {
        match = match | _p.barcode.like('$term%');
      }
      filter = filter & match;
    }
    return filter;
  }

  Product _toProduct(TypedResult row) {
    final p = row.readTable(_p);
    final own = row.readTableOrNull(_cp);
    return Product(
      barcode: p.barcode,
      name: p.name,
      brandId: p.brandId,
      brand: p.brand,
      categoryId: p.categoryId,
      category: p.category,
      priceKurus: own?.priceKurus ?? p.priceKurus,
      priceSource: PriceSource.values.byName(own?.priceSource ?? p.priceSource),
      basePriceKurus: p.basePriceKurus,
      vatRate: p.vatRate,
      unitsPerCase: p.unitsPerCase,
      imageUrl: p.imageUrl,
      thumbnailUrl: p.thumbnailUrl,
    );
  }
}

/// Sunucu deposunun onundeki sarmalayici; ekranlar farki bilmez.
class OfflineFirstProductRepository implements ProductRepository {
  OfflineFirstProductRepository(this._remote, this._local, this._fallback);

  final ProductRepository _remote;
  final ProductRepository _local;
  final OfflineFallback _fallback;

  Future<T> _read<T>(Future<T> Function(ProductRepository) call) =>
      _fallback.read(remote: () => call(_remote), local: () => call(_local));

  @override
  Future<ProductPage> getProducts(ProductQuery query) =>
      _read((r) => r.getProducts(query));

  @override
  Future<Product?> getByBarcode(String barcode, {String? customerId}) =>
      _read((r) => r.getByBarcode(barcode, customerId: customerId));

  @override
  Future<List<Product>> getByBarcodes(Iterable<String> barcodes,
          {String? customerId}) =>
      _read((r) => r.getByBarcodes(barcodes, customerId: customerId));

  @override
  Future<List<Brand>> getBrands() => _read((r) => r.getBrands());

  @override
  Future<List<Category>> getCategories() => _read((r) => r.getCategories());

  @override
  Future<String> uploadImage(String barcode, Uint8List bytes) =>
      _remote.uploadImage(barcode, bytes);
}
