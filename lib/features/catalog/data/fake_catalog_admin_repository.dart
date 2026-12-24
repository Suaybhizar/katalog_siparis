import 'package:dio/dio.dart';

import '../../../core/network/fake_problem.dart';
import '../../../core/text/turkish_text.dart';
import '../domain/catalog_admin_repository.dart';
import '../domain/catalog_filters.dart';
import 'fake_catalog_store.dart';

/// Ornek verilerle marka/kategori yonetimi (USE_FAKE_API=true); sunucunun
/// kurallarini taklit eder.
class FakeCatalogAdminRepository implements CatalogAdminRepository {
  FakeCatalogAdminRepository([FakeCatalogStore? store])
      : _store = store ?? FakeCatalogStore();

  final FakeCatalogStore _store;

  /// Silinen kaydin kimligi yeniden kullanilmaz.
  int _nextId = 1000;

  @override
  Future<Brand> createBrand(String name) async {
    _checkBrandName(name, null);
    final brand = Brand(id: _nextId++, name: _clean(name), rowVersion: '1');
    _store.brands.add(brand);
    return brand;
  }

  @override
  Future<Brand> updateBrand(
    int id,
    String name, {
    required String rowVersion,
  }) async {
    final index = _brandIndex(id);
    _checkVersion(_store.brands[index].rowVersion, rowVersion);
    _checkBrandName(name, id);
    return _store.brands[index] =
        Brand(id: id, name: _clean(name), rowVersion: _next(rowVersion));
  }

  @override
  Future<void> deleteBrand(int id) async {
    final index = _brandIndex(id);
    _checkUnused('marka', _store.products.where((p) => p.brandId == id).length);
    _store.brands.removeAt(index);
  }

  @override
  Future<Category> createCategory(CategoryDraft draft) async {
    _checkCategory(draft, null);
    final category = _category(_nextId++, draft, '1');
    _store.categories.add(category);
    return category;
  }

  @override
  Future<Category> updateCategory(
    int id,
    CategoryDraft draft, {
    required String rowVersion,
  }) async {
    final index = _categoryIndex(id);
    if (draft.parentId != null &&
        _store.withDescendants(id).contains(draft.parentId)) {
      throw _invalid('ParentId', 'Kategori kendi altına taşınamaz.');
    }
    _checkVersion(_store.categories[index].rowVersion, rowVersion);
    _checkCategory(draft, id);
    return _store.categories[index] = _category(id, draft, _next(rowVersion));
  }

  @override
  Future<void> deleteCategory(int id) async {
    final index = _categoryIndex(id);
    _checkUnused(
        'kategori', _store.products.where((p) => p.categoryId == id).length);
    final children = _store.categories.where((c) => c.parentId == id).length;
    if (children > 0) {
      throw fakeProblem(
          409,
          'Bu kategorinin $children alt kategorisi var; önce onları silin '
          'veya taşıyın.');
    }
    _store.categories.removeAt(index);
  }

  int _brandIndex(int id) {
    final index = _store.brands.indexWhere((b) => b.id == id);
    return index >= 0 ? index : throw fakeProblem(404, 'Marka bulunamadı.');
  }

  int _categoryIndex(int id) {
    final index = _store.categories.indexWhere((c) => c.id == id);
    return index >= 0 ? index : throw fakeProblem(404, 'Kategori bulunamadı.');
  }

  void _checkBrandName(String name, int? exceptId) {
    final error = CatalogNameRules.brandName(name);
    if (error != null) throw _invalid('Name', error);
    if (_store.brands
        .any((b) => b.id != exceptId && _key(b.name) == _key(name))) {
      throw fakeProblem(409, CatalogNameRules.duplicateBrandMessage);
    }
  }

  void _checkCategory(CategoryDraft d, int? exceptId) {
    final error = CatalogNameRules.categoryName(d.name);
    if (error != null) throw _invalid('Name', error);
    final order = CatalogNameRules.sortOrder('${d.sortOrder}');
    if (order != null) throw _invalid('SortOrder', order);
    if (d.parentId != null &&
        !_store.categories.any((c) => c.id == d.parentId)) {
      throw _invalid('ParentId', 'Üst kategori bulunamadı.');
    }
    if (_store.categories.any((c) =>
        c.id != exceptId &&
        c.parentId == d.parentId &&
        _key(c.name) == _key(d.name))) {
      throw fakeProblem(409, CatalogNameRules.duplicateCategoryMessage);
    }
  }

  /// Silinmis urunler de sayilir: geri getirilebilirler.
  void _checkUnused(String kind, int count) {
    if (count > 0) {
      throw fakeProblem(409,
          'Bu $kind $count üründe kullanılıyor; silinmiş ürünler de sayılır.');
    }
  }

  void _checkVersion(String current, String sent) {
    if (current != sent) {
      throw fakeProblem(
          409, 'Kayıt başka bir işlemle değişti, lütfen tekrar deneyin.');
    }
  }

  static Category _category(int id, CategoryDraft d, String version) =>
      Category(
        id: id,
        name: _clean(d.name),
        parentId: d.parentId,
        sortOrder: d.sortOrder,
        rowVersion: version,
      );

  static String _next(String version) => '${int.parse(version) + 1}';

  static String _clean(String name) =>
      name.trim().replaceAll(RegExp(r'\s+'), ' ');

  /// Sunucudaki gibi buyuk/kucuk harf ve I/İ/ı/i farki sayilmaz.
  static String _key(String name) =>
      turkishToLowerCase(_clean(name)).replaceAll('ı', 'i');

  static DioException _invalid(String field, String message) =>
      fakeProblem(400, 'Girilen bilgiler geçersiz.', errors: {
        field: [message],
      });
}
