import '../../../core/paging/paged_result.dart';
import 'admin_product.dart';

/// Urun yonetimi (yalnizca admin; digerlerine sunucu 403 doner).
abstract interface class ProductAdminRepository {
  /// Pasifler dahil sayfali liste; silinmis urun gorunmez.
  Future<PagedResult<AdminProduct>> getProducts(AdminProductQuery query);

  Future<AdminProduct> getProduct(int id);

  /// Kayitli barkod 409. Silinmis urunun barkodu ise kayit geri gelir.
  Future<AdminProduct> createProduct(ProductDraft draft);

  /// [rowVersion] eskiyse 409.
  Future<AdminProduct> updateProduct(
    int id,
    ProductDraft draft, {
    required String rowVersion,
  });

  Future<void> deleteProduct(int id);
}
