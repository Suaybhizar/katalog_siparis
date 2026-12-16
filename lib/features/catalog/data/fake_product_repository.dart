import '../../../core/text/turkish_text.dart';
import '../domain/catalog_filters.dart';
import '../domain/price_source.dart';
import '../domain/product.dart';
import '../domain/product_query.dart';
import '../domain/product_repository.dart';
import 'fake_catalog_data.dart';

/// Ornek verilerle calisir (USE_FAKE_API=true); backend olmadan gelistirme
/// ve testler icin. Sunucunun davranisini taklit eder: filtre, Turkce arama,
/// fiyat cozumu (ozel → musteri listesi → genel), siralama ve sayfalama.
class FakeProductRepository implements ProductRepository {
  FakeProductRepository({Duration latency = Duration.zero})
      : _latency = latency;

  final Duration _latency;

  static final List<Product> _general = [
    for (final r in FakeCatalogData.rows)
      Product(
        barcode: FakeCatalogData.barcodeOf(r.$1),
        name: r.$2,
        brandId: r.$3,
        brand: FakeCatalogData.brands.firstWhere((b) => b.id == r.$3).name,
        categoryId: r.$4,
        category:
            FakeCatalogData.categories.firstWhere((c) => c.id == r.$4).name,
        priceKurus: r.$5,
        basePriceKurus: r.$5,
        vatRate: 20,
        unitsPerCase: r.$6,
      ),
  ];

  @override
  Future<ProductPage> getProducts(ProductQuery query) async {
    if (query.page < 1 ||
        query.pageSize < 1 ||
        query.pageSize > ProductQuery.maxPageSize) {
      throw ArgumentError('Sayfa veya sayfa boyutu geçersiz.');
    }
    await _wait();

    final term = normalizeForSearch(query.search);
    final categories =
        query.categoryId == null ? null : _withDescendants(query.categoryId!);
    final matches = _priced(query.customerId).where((p) {
      if (query.brandId != null && p.brandId != query.brandId) return false;
      if (categories != null && !categories.contains(p.categoryId)) {
        return false;
      }
      return term.isEmpty || _matches(p, term);
    }).toList();

    int byName(Product a, Product b) {
      final c = compareTurkish(a.name, b.name);
      return c != 0 ? c : a.barcode.compareTo(b.barcode);
    }

    switch (query.sort) {
      case ProductSort.name:
        matches.sort(byName);
      case ProductSort.priceAsc:
        matches.sort((a, b) {
          final c = a.priceKurus.compareTo(b.priceKurus);
          return c != 0 ? c : byName(a, b);
        });
      case ProductSort.priceDesc:
        matches.sort((a, b) {
          final c = b.priceKurus.compareTo(a.priceKurus);
          return c != 0 ? c : byName(a, b);
        });
    }

    return ProductPage(
      items: matches
          .skip((query.page - 1) * query.pageSize)
          .take(query.pageSize)
          .toList(),
      page: query.page,
      pageSize: query.pageSize,
      totalCount: matches.length,
    );
  }

  @override
  Future<Product?> getByBarcode(String barcode, {String? customerId}) async {
    await _wait();
    for (final product in _priced(customerId)) {
      if (product.barcode == barcode) return product;
    }
    return null;
  }

  @override
  Future<List<Product>> getByBarcodes(
    Iterable<String> barcodes, {
    String? customerId,
  }) async {
    await _wait();
    final wanted = barcodes.toSet();
    return _priced(customerId)
        .where((p) => wanted.contains(p.barcode))
        .toList();
  }

  @override
  Future<List<Brand>> getBrands() async {
    await _wait();
    return [...FakeCatalogData.brands]
      ..sort((a, b) => compareTurkish(a.name, b.name));
  }

  @override
  Future<List<Category>> getCategories() async {
    await _wait();
    return [...FakeCatalogData.categories]..sort((a, b) {
        final c = a.sortOrder.compareTo(b.sortOrder);
        return c != 0 ? c : compareTurkish(a.name, b.name);
      });
  }

  Future<void> _wait() =>
      _latency == Duration.zero ? Future.value() : Future.delayed(_latency);

  /// Sunucudaki gibi: ad veya marka (Turkce harf/buyuk-kucuk harf duyarsiz),
  /// ya da barkodun basi.
  static bool _matches(Product p, String term) =>
      normalizeForSearch(p.name).contains(term) ||
      normalizeForSearch(p.brand).contains(term) ||
      (_digits.hasMatch(term) && p.barcode.startsWith(term));

  static final RegExp _digits = RegExp(r'^\d+$');

  static Set<int> _withDescendants(int id) {
    final result = <int>{};
    final pending = [id];
    while (pending.isNotEmpty) {
      final current = pending.removeLast();
      if (!result.add(current)) continue;
      pending.addAll(FakeCatalogData.categories
          .where((c) => c.parentId == current)
          .map((c) => c.id));
    }
    return result
        .where((c) => FakeCatalogData.categories.any((x) => x.id == c))
        .toSet();
  }

  static List<Product> _priced(String? customerId) {
    final special = FakeCatalogData.specialPricesOf(customerId);
    final listed = FakeCatalogData.listPricesOf(customerId);
    return [
      for (final p in _general)
        if (special[p.barcode] case final price?)
          _withPrice(p, price, PriceSource.special)
        else if (listed[p.barcode] case final price?)
          _withPrice(p, price, PriceSource.priceList)
        else
          p,
    ];
  }

  static Product _withPrice(Product p, int priceKurus, PriceSource source) =>
      Product(
        barcode: p.barcode,
        name: p.name,
        brandId: p.brandId,
        brand: p.brand,
        categoryId: p.categoryId,
        category: p.category,
        priceKurus: priceKurus,
        priceSource: source,
        basePriceKurus: p.basePriceKurus,
        vatRate: p.vatRate,
        unitsPerCase: p.unitsPerCase,
        imageUrl: p.imageUrl,
      );
}
