import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/text/turkish_text.dart';
import '../domain/product.dart';
import 'catalog_providers.dart';

/// Katalog listesinin siralama secenekleri.
enum CatalogSort {
  recommended('Önerilen'),
  priceAsc('Fiyat: artan'),
  priceDesc('Fiyat: azalan'),
  nameAsc('Ada göre (A-Z)');

  const CatalogSort(this.label);

  final String label;
}

final catalogSortProvider =
    StateProvider<CatalogSort>((ref) => CatalogSort.recommended);

/// Ekranda gosterilen liste: filtrelenmis urunler + secili siralama.
///
/// Siralama filtrelemeden ayri bir saglayicida tutuldu; boylece arama
/// ve kategori mantigi (catalog_providers.dart) degismeden kalir.
final visibleProductsProvider = Provider<AsyncValue<List<Product>>>((ref) {
  final products = ref.watch(filteredProductsProvider);
  final sort = ref.watch(catalogSortProvider);
  return products.whenData((list) {
    final sorted = [...list];
    switch (sort) {
      case CatalogSort.recommended:
        break;
      case CatalogSort.priceAsc:
        sorted.sort((a, b) => a.priceKurus.compareTo(b.priceKurus));
      case CatalogSort.priceDesc:
        sorted.sort((a, b) => b.priceKurus.compareTo(a.priceKurus));
      case CatalogSort.nameAsc:
        sorted.sort((a, b) => compareTurkish(a.name, b.name));
    }
    return sorted;
  });
});

/// Kategori basina urun sayisi (kenar cubugu ve ciplerde gosterilir).
final categoryCountsProvider = Provider<Map<String, int>>((ref) {
  final products = ref.watch(productsProvider).valueOrNull ?? const [];
  final counts = <String, int>{};
  for (final p in products) {
    counts.update(p.category, (c) => c + 1, ifAbsent: () => 1);
  }
  return counts;
});
