import 'order_status.dart';

/// Siparis listesi satiri; satirlar yerine sunucunun ozet sayilari ve toplami.
class OrderSummary {
  const OrderSummary({
    required this.id,
    required this.number,
    required this.customerId,
    required this.customerName,
    required this.status,
    required this.createdAt,
    required this.lineCount,
    required this.totalQuantity,
    required this.grandTotalKurus,
  });

  final String id;
  final String number;
  final String customerId;
  final String customerName;
  final OrderStatus status;
  final DateTime createdAt;
  final int lineCount;
  final int totalQuantity;
  final int grandTotalKurus;
}

/// Siparis listesinin bir sayfasi.
class OrderPage {
  const OrderPage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.totalCount,
  });

  final List<OrderSummary> items;
  final int page;
  final int pageSize;
  final int totalCount;

  bool get hasMore => page * pageSize < totalCount;
}
