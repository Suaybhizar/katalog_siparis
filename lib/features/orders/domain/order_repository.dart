import 'order.dart';
import 'order_line.dart';
import 'order_status.dart';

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

  /// Durumu degistirir ve guncel siparisi dondurur. Gecersiz gecis veya
  /// yetkisiz istek reddedilir (API: 409/403).
  Future<Order> changeStatus(String id, OrderStatus to, {String? note});
}
