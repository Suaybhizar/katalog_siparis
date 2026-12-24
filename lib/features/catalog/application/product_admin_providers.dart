import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../../../core/paging/paged_controller.dart';
import '../../../core/paging/paged_result.dart';
import '../data/api_product_admin_repository.dart';
import '../data/fake_product_admin_repository.dart';
import '../domain/admin_product.dart';
import '../domain/product_admin_repository.dart';
import 'catalog_providers.dart';

/// Urun yonetimi (yalnizca admin). Arayuzdeki rol kontrolu gorunum icindir;
/// sunucu admin olmayana 403 doner.
final productAdminRepositoryProvider = Provider<ProductAdminRepository>((ref) {
  if (Env.useFakeApi) {
    return FakeProductAdminRepository(ref.watch(fakeCatalogStoreProvider));
  }
  return ApiProductAdminRepository(ref.watch(dioProvider));
});

final adminProductSearchProvider =
    StateProvider.autoDispose<String>((ref) => '');

/// Listenin arama disindaki filtreleri.
class AdminProductFilter {
  const AdminProductFilter({this.brandId, this.categoryId, this.isActive});

  final int? brandId;
  final int? categoryId;

  /// null: aktif ve pasif birlikte.
  final bool? isActive;

  int get count =>
      [brandId, categoryId, isActive].where((v) => v != null).length;

  @override
  bool operator ==(Object other) =>
      other is AdminProductFilter &&
      other.brandId == brandId &&
      other.categoryId == categoryId &&
      other.isActive == isActive;

  @override
  int get hashCode => Object.hash(brandId, categoryId, isActive);
}

final adminProductFilterProvider =
    StateProvider.autoDispose<AdminProductFilter>(
        (ref) => const AdminProductFilter());

class AdminProductsController extends PagedListController<AdminProduct> {
  @override
  void watchInputs() {
    ref.watch(productAdminRepositoryProvider);
    ref.watch(adminProductSearchProvider);
    ref.watch(adminProductFilterProvider);
  }

  @override
  Future<PagedResult<AdminProduct>> load(int page) {
    final filter = ref.read(adminProductFilterProvider);
    return ref.read(productAdminRepositoryProvider).getProducts(
          AdminProductQuery(
            search: ref.read(adminProductSearchProvider).trim(),
            brandId: filter.brandId,
            categoryId: filter.categoryId,
            isActive: filter.isActive,
            page: page,
          ),
        );
  }

  @override
  Object keyOf(AdminProduct item) => item.id;
}

final adminProductsProvider = AsyncNotifierProvider.autoDispose<
    AdminProductsController,
    PagedState<AdminProduct>>(AdminProductsController.new);

final adminProductProvider =
    FutureProvider.autoDispose.family<AdminProduct, int>((ref, id) {
  return ref.watch(productAdminRepositoryProvider).getProduct(id);
});

/// Ekleme, guncelleme ve silme. Basarili islemden sonra yonetim listesi ve
/// katalog tazelenir. Hatalar cagirana oldugu gibi iletilir.
class ProductAdminActions {
  ProductAdminActions(this._ref);

  final Ref _ref;

  ProductAdminRepository get _repository =>
      _ref.read(productAdminRepositoryProvider);

  Future<AdminProduct> save(
    ProductDraft draft, {
    AdminProduct? existing,
  }) async {
    final saved = existing == null
        ? await _repository.createProduct(draft)
        : await _repository.updateProduct(existing.id, draft,
            rowVersion: existing.rowVersion);
    _refresh(saved.id);
    return saved;
  }

  Future<void> delete(int id) async {
    await _repository.deleteProduct(id);
    // Silinen urunun ayrintisi istenmez (404); ekran zaten kapanir.
    _refresh(null);
  }

  void _refresh(int? id) {
    _ref.invalidate(adminProductsProvider);
    if (id != null) _ref.invalidate(adminProductProvider(id));
    _ref.invalidate(catalogProvider);
    _ref.invalidate(productByBarcodeProvider);
  }
}

final productAdminActionsProvider =
    Provider<ProductAdminActions>(ProductAdminActions.new);
