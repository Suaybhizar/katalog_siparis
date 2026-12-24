import '../domain/catalog_filters.dart';
import 'fake_catalog_data.dart';

/// Sahte modun bellekteki katalogu. Katalog ve yonetim depolari ayni ornegi
/// paylasir: yonetimde degisen urun katalogda da gorunur. Uygulama kapaninca
/// ornek veriye doner.
class FakeCatalogStore {
  final List<Brand> brands = [...FakeCatalogData.brands];
  final List<Category> categories = [...FakeCatalogData.categories];
  final List<FakeProduct> products = [
    for (final r in FakeCatalogData.rows)
      FakeProduct(
        id: r.$1,
        barcode: FakeCatalogData.barcodeOf(r.$1),
        name: r.$2,
        brandId: r.$3,
        categoryId: r.$4,
        unit: 'Adet',
        packSize: r.$6,
        vatRate: 20,
        basePriceKurus: r.$5,
      ),
  ];

  String brandName(int id) => brands.firstWhere((b) => b.id == id).name;

  String categoryName(int id) => categories.firstWhere((c) => c.id == id).name;

  /// Kategori ve tum alt kategorileri; kategori yoksa bos.
  Set<int> withDescendants(int id) {
    final result = <int>{};
    final pending = [id];
    while (pending.isNotEmpty) {
      final current = pending.removeLast();
      if (!result.add(current)) continue;
      pending.addAll(
          categories.where((c) => c.parentId == current).map((c) => c.id));
    }
    return result.where((c) => categories.any((x) => x.id == c)).toSet();
  }
}

class FakeProduct {
  FakeProduct({
    required this.id,
    required this.barcode,
    required this.name,
    required this.brandId,
    required this.categoryId,
    required this.unit,
    required this.packSize,
    required this.vatRate,
    required this.basePriceKurus,
    this.isActive = true,
  });

  final int id;
  final String barcode;
  String name;
  int brandId;
  int categoryId;
  String unit;
  int packSize;
  int vatRate;
  int basePriceKurus;
  bool isActive;
  bool isDeleted = false;
  String? imageUrl;

  /// Sunucudaki RowVersion yerine; her degisiklikte artar.
  int version = 1;
}
