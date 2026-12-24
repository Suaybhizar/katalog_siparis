import '../../../core/network/fake_problem.dart';
import '../../../core/paging/paged_result.dart';
import '../../../core/text/turkish_text.dart';
import '../domain/admin_product.dart';
import '../domain/product_admin_repository.dart';
import 'fake_catalog_store.dart';

/// Ornek verilerle urun yonetimi (USE_FAKE_API=true). Sunucunun kurallarini
/// taklit eder: dogrulama, ayni barkod, eski surum, silineni geri getirme.
class FakeProductAdminRepository implements ProductAdminRepository {
  FakeProductAdminRepository([FakeCatalogStore? store])
      : _store = store ?? FakeCatalogStore();

  final FakeCatalogStore _store;

  static final _digits = RegExp(r'^\d+$');

  @override
  Future<PagedResult<AdminProduct>> getProducts(AdminProductQuery query) async {
    final term = normalizeForSearch(query.search);
    final categories = query.categoryId == null
        ? null
        : _store.withDescendants(query.categoryId!);
    final matches = _store.products.where((p) {
      if (p.isDeleted) return false;
      if (query.isActive != null && p.isActive != query.isActive) return false;
      if (query.brandId != null && p.brandId != query.brandId) return false;
      if (categories != null && !categories.contains(p.categoryId)) {
        return false;
      }
      return term.isEmpty ||
          normalizeForSearch(p.name).contains(term) ||
          normalizeForSearch(_store.brandName(p.brandId)).contains(term) ||
          (_digits.hasMatch(term) && p.barcode.startsWith(term));
    }).toList()
      ..sort((a, b) {
        final c = compareTurkish(a.name, b.name);
        return c != 0 ? c : a.barcode.compareTo(b.barcode);
      });

    return PagedResult(
      items: matches
          .skip((query.page - 1) * query.pageSize)
          .take(query.pageSize)
          .map(_toDomain)
          .toList(),
      page: query.page,
      pageSize: query.pageSize,
      totalCount: matches.length,
    );
  }

  @override
  Future<AdminProduct> getProduct(int id) async => _toDomain(_find(id));

  @override
  Future<AdminProduct> createProduct(ProductDraft draft) async {
    _validate(draft, checkBarcode: true);
    final barcode = draft.barcode.trim();
    var product =
        _store.products.where((p) => p.barcode == barcode).firstOrNull;
    if (product != null && !product.isDeleted) {
      throw fakeProblem(409, 'Bu barkodla kayıtlı bir ürün zaten var.');
    }
    if (product == null) {
      final lastId =
          _store.products.fold(0, (max, p) => p.id > max ? p.id : max);
      product = FakeProduct(
        id: lastId + 1,
        barcode: barcode,
        name: draft.name,
        brandId: draft.brandId,
        categoryId: draft.categoryId,
        unit: draft.unit,
        packSize: draft.packSize,
        vatRate: draft.vatRate,
        basePriceKurus: draft.basePriceKurus,
      );
      _store.products.add(product);
    }
    product.isDeleted = false;
    _apply(product, draft);
    return _toDomain(product);
  }

  @override
  Future<AdminProduct> updateProduct(
    int id,
    ProductDraft draft, {
    required String rowVersion,
  }) async {
    final product = _find(id);
    _validate(draft, checkBarcode: false);
    if ('${product.version}' != rowVersion) {
      throw fakeProblem(
          409, 'Kayıt başka bir işlemle değişti, lütfen tekrar deneyin.');
    }
    _apply(product, draft);
    return _toDomain(product);
  }

  @override
  Future<void> deleteProduct(int id) async {
    _find(id)
      ..isDeleted = true
      ..version += 1;
  }

  FakeProduct _find(int id) =>
      _store.products.where((p) => p.id == id && !p.isDeleted).firstOrNull ??
      (throw fakeProblem(404, 'Ürün bulunamadı.'));

  void _apply(FakeProduct product, ProductDraft draft) => product
    ..name = draft.name.trim()
    ..brandId = draft.brandId
    ..categoryId = draft.categoryId
    ..unit = draft.unit.trim()
    ..packSize = draft.packSize
    ..vatRate = draft.vatRate
    ..basePriceKurus = draft.basePriceKurus
    ..isActive = draft.isActive
    ..version += 1;

  void _validate(ProductDraft d, {required bool checkBarcode}) {
    final errors = <String, String?>{
      if (checkBarcode) 'Barcode': ProductRules.barcode(d.barcode),
      'Name': ProductRules.name(d.name),
      'Unit': ProductRules.unit(d.unit),
      'PackSize': ProductRules.packSize('${d.packSize}'),
      'VatRate': ProductRules.vatRate('${d.vatRate}'),
      if (!_store.brands.any((b) => b.id == d.brandId))
        'BrandId': 'Seçilen marka bulunamadı.',
      if (!_store.categories.any((c) => c.id == d.categoryId))
        'CategoryId': 'Seçilen kategori bulunamadı.',
    }..removeWhere((_, v) => v == null);
    if (errors.isNotEmpty) {
      throw fakeProblem(400, 'Girilen bilgiler geçersiz.', errors: {
        for (final e in errors.entries) e.key: [e.value],
      });
    }
  }

  AdminProduct _toDomain(FakeProduct p) => AdminProduct(
        id: p.id,
        barcode: p.barcode,
        name: p.name,
        brandId: p.brandId,
        brand: _store.brandName(p.brandId),
        categoryId: p.categoryId,
        category: _store.categoryName(p.categoryId),
        unit: p.unit,
        packSize: p.packSize,
        vatRate: p.vatRate,
        basePriceKurus: p.basePriceKurus,
        isActive: p.isActive,
        rowVersion: '${p.version}',
        imageUrl: p.imageUrl,
      );
}
