import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../../../core/text/turkish_text.dart';
import '../data/api_product_repository.dart';
import '../data/fake_product_repository.dart';
import '../domain/product.dart';
import '../domain/product_query.dart';
import '../domain/product_repository.dart';

/// Sahte/gercek secimi tek yerde yapilir; ekranlar bundan habersizdir.
/// Testlerde overrideWithValue ile baska bir repository verilebilir.
final productRepositoryProvider = Provider<ProductRepository>((ref) {
  if (Env.useFakeApi) return FakeProductRepository();
  return ApiProductRepository(ref.watch(dioProvider));
});

/// GECICI (Adim 3 → Adim 4): ekranlar henuz sayfali degil; ilk 100 urun
/// alinir, filtre ve arama istemcide kalir. Adim 4'te sayfali
/// CatalogController ve sunucu aramasiyla degisecek.
final productsProvider = FutureProvider<List<Product>>((ref) async {
  final page = await ref
      .watch(productRepositoryProvider)
      .getProducts(const ProductQuery(pageSize: ProductQuery.maxPageSize));
  return page.items;
});

/// Detay ekrani icin tek urun. Ekran kapaninca bellekten atilir.
final productByBarcodeProvider =
    FutureProvider.autoDispose.family<Product?, String>((ref, barcode) {
  return ref.watch(productRepositoryProvider).getByBarcode(barcode);
});

final searchQueryProvider = StateProvider<String>((ref) => '');

final selectedCategoryProvider = StateProvider<String?>((ref) => null);

final categoriesProvider = Provider<List<String>>((ref) {
  final products = ref.watch(productsProvider).valueOrNull ?? const [];
  final categories = products.map((p) => p.category).toSet().toList()..sort();
  return categories;
});

final filteredProductsProvider = Provider<AsyncValue<List<Product>>>((ref) {
  final products = ref.watch(productsProvider);
  final query = normalizeForSearch(ref.watch(searchQueryProvider));
  final category = ref.watch(selectedCategoryProvider);

  return products.whenData(
    (list) => list
        .where((p) =>
            (category == null || p.category == category) &&
            matchesSearch(p, query))
        .toList(),
  );
});

/// [query] normalizeForSearch'ten gecmis olmali.
bool matchesSearch(Product product, String query) {
  if (query.isEmpty) return true;
  return normalizeForSearch(product.name).contains(query) ||
      normalizeForSearch(product.brand).contains(query) ||
      product.barcode.contains(query);
}
