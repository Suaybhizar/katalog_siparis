import 'dart:convert';
import 'dart:typed_data';

import '../../../core/network/fake_problem.dart';
import '../../../core/text/turkish_text.dart';
import '../domain/catalog_filters.dart';
import '../domain/price_source.dart';
import '../domain/product.dart';
import '../domain/product_image_upload.dart';
import '../domain/product_query.dart';
import '../domain/product_repository.dart';
import 'fake_catalog_data.dart';
import 'fake_catalog_store.dart';

/// Ornek verilerle calisir (USE_FAKE_API=true); backend olmadan gelistirme
/// ve testler icin. Sunucunun davranisini taklit eder: filtre, Turkce arama,
/// fiyat cozumu (ozel → musteri listesi → genel), siralama ve sayfalama.
class FakeProductRepository implements ProductRepository {
  FakeProductRepository({
    Duration latency = Duration.zero,
    FakeCatalogStore? store,
  })  : _latency = latency,
        _store = store ?? FakeCatalogStore();

  final Duration _latency;

  final FakeCatalogStore _store;

  /// Katalogda yalnizca aktif urunler gorunur.
  List<Product> get _general => [
        for (final p in _store.products)
          if (p.isActive && !p.isDeleted)
            Product(
              barcode: p.barcode,
              name: p.name,
              brandId: p.brandId,
              brand: _store.brandName(p.brandId),
              categoryId: p.categoryId,
              category: _store.categoryName(p.categoryId),
              priceKurus: p.basePriceKurus,
              basePriceKurus: p.basePriceKurus,
              vatRate: p.vatRate,
              unitsPerCase: p.packSize,
              imageUrl: p.imageUrl,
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
    final categories = query.categoryId == null
        ? null
        : _store.withDescendants(query.categoryId!);
    final matches = _catalog(query.customerId).where((p) {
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
    for (final product in _catalog(customerId)) {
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
    return _catalog(customerId)
        .where((p) => wanted.contains(p.barcode))
        .toList();
  }

  @override
  Future<List<Brand>> getBrands() async {
    await _wait();
    return [..._store.brands]..sort((a, b) => compareTurkish(a.name, b.name));
  }

  @override
  Future<List<Category>> getCategories() async {
    await _wait();
    return [..._store.categories]..sort((a, b) {
        final c = a.sortOrder.compareTo(b.sortOrder);
        return c != 0 ? c : compareTurkish(a.name, b.name);
      });
  }

  @override
  Future<String> uploadImage(String barcode, Uint8List bytes) async {
    await _wait();
    final error = ProductImageUpload.validate(bytes);
    if (error != null) {
      throw fakeProblem(400, 'Gönderilen bilgiler geçersiz.', errors: {
        'file': [error],
      });
    }
    final product = _store.products
        .where((p) => p.barcode == barcode && !p.isDeleted)
        .firstOrNull;
    if (product == null) throw fakeProblem(404, 'Ürün bulunamadı.');
    final type = ProductImageType.detect(bytes)!;
    product.version++;
    return product.imageUrl =
        'data:${type.mimeType};base64,${base64Encode(bytes)}';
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

  List<Product> _catalog(String? customerId) {
    final special = FakeCatalogData.specialPricesOf(customerId);
    final listed = FakeCatalogData.listPricesOf(customerId);
    return [
      for (final p in _general)
        if (special[p.barcode] case final price?)
          _copy(p, price, PriceSource.special)
        else if (listed[p.barcode] case final price?)
          _copy(p, price, PriceSource.priceList)
        else
          p,
    ];
  }

  static Product _copy(Product p, int priceKurus, PriceSource source) =>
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
        thumbnailUrl: p.thumbnailUrl,
      );
}
