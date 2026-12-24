import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../data/api_catalog_admin_repository.dart';
import '../data/fake_catalog_admin_repository.dart';
import '../domain/catalog_admin_repository.dart';
import '../domain/catalog_filters.dart';
import 'catalog_providers.dart';
import 'product_admin_providers.dart';

/// Marka ve kategori yonetimi (yalnizca admin). Arayuzdeki rol kontrolu
/// gorunum icindir; sunucu admin olmayana 403 doner.
final catalogAdminRepositoryProvider = Provider<CatalogAdminRepository>((ref) {
  if (Env.useFakeApi) {
    return FakeCatalogAdminRepository(ref.watch(fakeCatalogStoreProvider));
  }
  return ApiCatalogAdminRepository(ref.watch(dioProvider));
});

/// Ekleme, guncelleme ve silme. Sonra marka/kategori listeleri ve adlarin
/// gorundugu urun listeleri tazelenir. Hatalar cagirana iletilir.
class CatalogAdminActions {
  CatalogAdminActions(this._ref);

  final Ref _ref;

  CatalogAdminRepository get _repository =>
      _ref.read(catalogAdminRepositoryProvider);

  Future<void> saveBrand(String name, {Brand? existing}) async {
    existing == null
        ? await _repository.createBrand(name)
        : await _repository.updateBrand(existing.id, name,
            rowVersion: existing.rowVersion);
    refresh();
  }

  Future<void> deleteBrand(int id) async {
    await _repository.deleteBrand(id);
    // Silinen markayla suzulen katalog bos kalmasin.
    final selected = _ref.read(selectedBrandProvider.notifier);
    if (selected.state == id) selected.state = null;
    refresh();
  }

  Future<void> saveCategory(CategoryDraft draft, {Category? existing}) async {
    existing == null
        ? await _repository.createCategory(draft)
        : await _repository.updateCategory(existing.id, draft,
            rowVersion: existing.rowVersion);
    refresh();
  }

  Future<void> deleteCategory(int id) async {
    await _repository.deleteCategory(id);
    final selected = _ref.read(selectedCategoryProvider.notifier);
    if (selected.state == id) selected.state = null;
    refresh();
  }

  void refresh() {
    _ref.invalidate(brandsProvider);
    _ref.invalidate(categoriesProvider);
    _ref.invalidate(adminProductsProvider);
    _ref.invalidate(catalogProvider);
    _ref.invalidate(productByBarcodeProvider);
  }
}

final catalogAdminActionsProvider =
    Provider<CatalogAdminActions>(CatalogAdminActions.new);
