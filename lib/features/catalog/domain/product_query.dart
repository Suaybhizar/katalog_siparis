import 'product.dart';

/// Sunucudaki siralama secenekleri (GET /products?sort=...).
enum ProductSort {
  name('name'),
  priceAsc('priceAsc'),
  priceDesc('priceDesc');

  const ProductSort(this.apiValue);
  final String apiValue;
}

/// Katalog sorgusu. Filtre, arama ve siralama sunucuda yapilir.
class ProductQuery {
  const ProductQuery({
    this.search = '',
    this.brandId,
    this.categoryId,
    this.sort = ProductSort.name,
    this.customerId,
    this.page = 1,
    this.pageSize = defaultPageSize,
  });

  static const int defaultPageSize = 20;

  /// Sunucunun izin verdigi en buyuk sayfa (CLAUDE.md §8).
  static const int maxPageSize = 100;

  final String search;
  final int? brandId;

  /// Alt kategoriler dahil.
  final int? categoryId;
  final ProductSort sort;

  /// Fiyatin cozulecegi musteri. Bayide sunucu bunu yok sayar.
  final String? customerId;
  final int page;
  final int pageSize;

  ProductQuery copyWith({int? page}) => ProductQuery(
        search: search,
        brandId: brandId,
        categoryId: categoryId,
        sort: sort,
        customerId: customerId,
        page: page ?? this.page,
        pageSize: pageSize,
      );

  @override
  bool operator ==(Object other) =>
      other is ProductQuery &&
      other.search == search &&
      other.brandId == brandId &&
      other.categoryId == categoryId &&
      other.sort == sort &&
      other.customerId == customerId &&
      other.page == page &&
      other.pageSize == pageSize;

  @override
  int get hashCode => Object.hash(
      search, brandId, categoryId, sort, customerId, page, pageSize);
}

/// Bir sayfa urun ve toplam sayi.
class ProductPage {
  const ProductPage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.totalCount,
  });

  final List<Product> items;
  final int page;
  final int pageSize;
  final int totalCount;

  bool get hasMore => page * pageSize < totalCount;
}
