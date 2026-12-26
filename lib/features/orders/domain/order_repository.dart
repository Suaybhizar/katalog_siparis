import 'order.dart';
import 'order_line.dart';
import 'order_status.dart';
import 'order_summary.dart';

abstract interface class OrderRepository {
  /// Sayfali liste, yeniden eskiye. [status] verilirse yalnizca o durum.
  Future<OrderPage> getOrders(
      {int page = 1, int pageSize = 20, OrderStatus? status});

  Future<Order?> getOrder(String id);

  /// Siparisi gonderir; sunucu numara, fiyat ve toplamlari verir. Ayni
  /// [idempotencyKey] ile tekrar gonderim ayni siparisi dondurur.
  /// [expectedTotalKurus] verilir ve sunucunun toplami farkliysa siparis
  /// acilmaz, PriceChangedException firlatilir (D-051).
  Future<Order> submitOrder({
    required String customerId,
    required String customerName,
    required List<OrderLine> lines,
    required String idempotencyKey,
    String? note,
    int? expectedTotalKurus,
  });

  /// Durumu degistirir ve guncel siparisi dondurur. Gecersiz gecis veya
  /// yetkisiz istek reddedilir (API: 409/403).
  Future<Order> changeStatus(String id, OrderStatus to, {String? note});
}
