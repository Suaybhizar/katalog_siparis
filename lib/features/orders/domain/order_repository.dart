import 'order.dart';
import 'order_line.dart';

abstract interface class OrderRepository {
  Future<List<Order>> getOrders();

  Future<Order?> getOrder(String id);

  /// Siparisi gonderir; sunucu numara ve tarih verir.
  Future<Order> submitOrder({
    required String customerId,
    required String customerName,
    required List<OrderLine> lines,
    String? note,
  });
}
