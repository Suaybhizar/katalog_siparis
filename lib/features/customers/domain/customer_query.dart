import 'customer.dart';

/// Musteri listesi sorgusu. Arama sunucuda yapilir (Turkce harf duyarsiz,
/// D-034); vergi numarasinda yalnizca baslangic eslesir.
class CustomerQuery {
  const CustomerQuery({
    this.search = '',
    this.activeOnly = false,
    this.page = 1,
    this.pageSize = defaultPageSize,
  });

  static const defaultPageSize = 30;

  /// Sunucunun kabul ettigi en buyuk sayfa.
  static const maxPageSize = 100;

  final String search;

  /// true: yalnizca aktif musteriler (siparis icin secim).
  final bool activeOnly;
  final int page;
  final int pageSize;

  CustomerQuery copyWith({int? page}) => CustomerQuery(
        search: search,
        activeOnly: activeOnly,
        page: page ?? this.page,
        pageSize: pageSize,
      );

  @override
  bool operator ==(Object other) =>
      other is CustomerQuery &&
      other.search == search &&
      other.activeOnly == activeOnly &&
      other.page == page &&
      other.pageSize == pageSize;

  @override
  int get hashCode => Object.hash(search, activeOnly, page, pageSize);
}

class CustomerPage {
  const CustomerPage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.totalCount,
  });

  final List<Customer> items;
  final int page;
  final int pageSize;
  final int totalCount;

  bool get hasMore => page * pageSize < totalCount;
}
