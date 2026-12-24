import 'catalog_filters.dart';

/// Marka ve kategori yonetimi (yalnizca admin; digerlerine sunucu 403 doner).
/// Ayni ad, eski surum ve kullanilan kaydi silme 409. Okuma
/// ProductRepository'de.
abstract interface class CatalogAdminRepository {
  Future<Brand> createBrand(String name);

  Future<Brand> updateBrand(int id, String name, {required String rowVersion});

  Future<void> deleteBrand(int id);

  Future<Category> createCategory(CategoryDraft draft);

  /// Kategori kendi altina tasinamaz (400, parentId).
  Future<Category> updateCategory(
    int id,
    CategoryDraft draft, {
    required String rowVersion,
  });

  Future<void> deleteCategory(int id);
}
