/// Müşteri bazlı satış (iptaller hariç), KDV dahil tutara göre azalan ilk N
/// müşteri. Toplamlar ve [customerCount] aralığın tamamınındır; listede
/// olmayanların payı [otherCount], [otherGrandTotalKurus].
class CustomerSalesReport {
  const CustomerSalesReport({
    required this.customers,
    required this.customerCount,
    required this.totalOrderCount,
    required this.totalExVatKurus,
    required this.totalGrandTotalKurus,
  });

  final List<CustomerSales> customers;
  final int customerCount;
  final int totalOrderCount;
  final int totalExVatKurus;
  final int totalGrandTotalKurus;

  int get otherCount => customerCount - customers.length;
  int get otherOrderCount =>
      totalOrderCount - customers.fold(0, (sum, c) => sum + c.orderCount);
  int get otherGrandTotalKurus =>
      totalGrandTotalKurus -
      customers.fold(0, (sum, c) => sum + c.grandTotalKurus);
}

class CustomerSales {
  const CustomerSales({
    required this.customerId,
    required this.code,
    required this.title,
    required this.orderCount,
    required this.subtotalExVatKurus,
    required this.grandTotalKurus,
  });

  final int customerId;
  final String code;
  final String title;
  final int orderCount;
  final int subtotalExVatKurus;
  final int grandTotalKurus;
}

/// En çok satan ilk N ürün (iptaller hariç). Tutar KDV hariç, iskonto
/// düşülmüş. Toplamlar ve [productCount] aralığın tamamınındır.
class TopProductsReport {
  const TopProductsReport({
    required this.products,
    required this.productCount,
    required this.totalQuantity,
    required this.totalExVatKurus,
  });

  final List<TopProduct> products;
  final int productCount;
  final int totalQuantity;
  final int totalExVatKurus;

  int get otherCount => productCount - products.length;
  int get otherQuantity =>
      totalQuantity - products.fold(0, (sum, p) => sum + p.quantity);
  int get otherExVatKurus =>
      totalExVatKurus - products.fold(0, (sum, p) => sum + p.totalExVatKurus);
}

class TopProduct {
  const TopProduct({
    required this.productId,
    required this.barcode,
    required this.name,
    required this.orderCount,
    required this.quantity,
    required this.totalExVatKurus,
  });

  final int productId;
  final String barcode;
  final String name;
  final int orderCount;
  final int quantity;
  final int totalExVatKurus;
}

enum TopProductSort {
  amount('amount', 'Tutar'),
  quantity('quantity', 'Adet');

  const TopProductSort(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

/// Listede gösterilen kayıt sayısı; üst sınır sunucudakiyle aynı
/// (SalesRanking.MaxLimit).
abstract final class SalesReportLimit {
  static const initial = 20;
  static const max = 100;
}
