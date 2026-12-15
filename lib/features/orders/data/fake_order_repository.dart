import '../domain/order.dart';
import '../domain/order_line.dart';
import '../domain/order_repository.dart';
import '../domain/order_status.dart';

/// Siparisleri bellekte tutar; uygulama kapaninca silinir.
class FakeOrderRepository implements OrderRepository {
  final List<Order> _orders = [];
  int _sequence = 0;

  @override
  Future<List<Order>> getOrders() async =>
      List.unmodifiable(_orders.reversed); // en yeni ustte

  @override
  Future<Order?> getOrder(String id) async {
    for (final order in _orders) {
      if (order.id == id) return order;
    }
    return null;
  }

  @override
  Future<Order> submitOrder({
    required String customerId,
    required String customerName,
    required List<OrderLine> lines,
    String? note,
  }) async {
    if (lines.isEmpty) {
      throw ArgumentError('Boş sipariş gönderilemez.');
    }
    _sequence++;
    final order = Order(
      id: 'S-${_sequence.toString().padLeft(5, '0')}',
      customerId: customerId,
      customerName: customerName,
      createdAt: DateTime.now(),
      status: OrderStatus.submitted,
      lines: List.unmodifiable(lines),
      note: note,
    );
    _orders.add(order);
    return order;
  }
}
