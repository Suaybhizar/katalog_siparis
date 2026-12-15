import 'package:dio/dio.dart';

import '../domain/order.dart';
import '../domain/order_line.dart';
import '../domain/order_repository.dart';
import '../domain/order_status.dart';

/// API hazir oldugunda orderRepositoryProvider bu sinifa cevrilecek.
/// API tutarlari ondalikli TL olarak alip verir; uygulama icinde kurus int.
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

  static Order _orderFromJson(Map<String, dynamic> json) => Order(
        id: json['id'].toString(),
        customerId: json['customerId'].toString(),
        customerName: json['customerName'] as String? ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
        status: OrderStatus.values.byName(json['status'] as String),
        note: json['note'] as String?,
        lines: [
          for (final line in (json['lines'] as List<dynamic>? ?? []))
            _lineFromJson(line as Map<String, dynamic>),
        ],
      );

  static OrderLine _lineFromJson(Map<String, dynamic> json) => OrderLine(
        barcode: json['barcode'] as String,
        productName: json['productName'] as String? ?? '',
        unitsPerCase: json['unitsPerCase'] as int? ?? 1,
        caseCount: json['caseCount'] as int,
        unitPriceKurus: ((json['unitPrice'] as num) * 100).round(),
        vatRate: json['vatRate'] as int,
      );
}
