import 'package:dio/dio.dart';

import '../../../core/formatting/money_parser.dart';
import '../domain/order.dart';
import '../domain/order_line.dart';
import '../domain/order_repository.dart';
import '../domain/order_status.dart';
import '../domain/order_status_change.dart';

/// Siparis API'si. Detay ve durum gecisi hazir (`GET /orders/{id}`,
/// `POST /orders/{id}/status`); liste ve olusturma sonraki parcada.
/// API tutarlari metin olarak gonderir (D-030); uygulama icinde kurus int.
class ApiOrderRepository implements OrderRepository {
  ApiOrderRepository(this._dio);

  final Dio _dio;

  @override
  Future<List<Order>> getOrders() async {
    final response = await _dio.get<List<dynamic>>('/orders');
    return (response.data ?? [])
        .cast<Map<String, dynamic>>()
        .map(_orderFromJson)
        .toList();
  }

  @override
  Future<Order?> getOrder(String id) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/orders/$id',
      options: Options(validateStatus: (s) => s == 200 || s == 404),
    );
    if (response.statusCode == 404 || response.data == null) return null;
    return _orderFromJson(response.data!);
  }

  @override
  Future<Order> submitOrder({
    required String customerId,
    required String customerName,
    required List<OrderLine> lines,
    String? note,
  }) async {
    // Fiyat istemciden gonderilir ama sunucu kendi fiyatiyla dogrulamalidir.
    final response = await _dio.post<Map<String, dynamic>>('/orders', data: {
      'customerId': customerId,
      'note': note,
      'lines': [
        for (final line in lines)
          {
            'barcode': line.barcode,
            'caseCount': line.caseCount,
            'quantity': line.quantity,
            'unitPrice': line.unitPriceKurus / 100,
          },
      ],
    });
    return _orderFromJson(response.data!);
  }

  @override
  Future<Order> changeStatus(String id, OrderStatus to, {String? note}) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/orders/$id/status',
      data: {'toStatus': to.apiName, 'note': note},
    );
    return _orderFromJson(response.data!);
  }

  static Order _orderFromJson(Map<String, dynamic> json) => Order(
        id: json['id'].toString(),
        number: json['orderNumber'] as String?,
        customerId: json['customerId'].toString(),
        customerName: json['customerTitle'] as String? ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
        status: OrderStatus.fromApi(json['status'] as String),
        note: json['note'] as String?,
        lines: [
          for (final line in (json['items'] as List<dynamic>? ?? []))
            _lineFromJson(line as Map<String, dynamic>),
        ],
        history: [
          for (final entry in (json['history'] as List<dynamic>? ?? []))
            _historyFromJson(entry as Map<String, dynamic>),
        ],
        allowedTransitions: [
          for (final status
              in (json['allowedTransitions'] as List<dynamic>? ?? []))
            OrderStatus.fromApi(status as String),
        ],
      );

  /// Sunucu satiri adet olarak tutar; koli bilgisi yok, koli ici 1 sayilir.
  static OrderLine _lineFromJson(Map<String, dynamic> json) => OrderLine(
        barcode: json['barcode'] as String,
        productName: json['productName'] as String? ?? '',
        unitsPerCase: 1,
        caseCount: json['quantity'] as int,
        unitPriceKurus: parseMoneyToKurus(json['unitPriceExVat']),
        vatRate: (json['vatRate'] as num).round(),
      );

  static OrderStatusChange _historyFromJson(Map<String, dynamic> json) =>
      OrderStatusChange(
        from: json['fromStatus'] == null
            ? null
            : OrderStatus.fromApi(json['fromStatus'] as String),
        to: OrderStatus.fromApi(json['toStatus'] as String),
        changedByName: json['changedByName'] as String? ?? '',
        changedAt: DateTime.parse(json['changedAt'] as String).toLocal(),
        note: json['note'] as String?,
      );
}
