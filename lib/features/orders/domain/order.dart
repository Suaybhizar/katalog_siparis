import 'order_line.dart';
import 'order_status.dart';

class Order {
  const Order({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.createdAt,
    required this.status,
    required this.lines,
    this.note,
  });

  final String id;
  final String customerId;

  /// Musteri adi da kopyalanir: musteri kaydi degisse de siparis okunabilir kalir.
  final String customerName;
  final DateTime createdAt;
  final OrderStatus status;
  final List<OrderLine> lines;
  final String? note;

  OrderTotals get totals => OrderTotals.of(lines);
}
