import 'package:dio/dio.dart';

import '../../../core/formatting/money_input.dart' show kurusToApi;
import '../../../core/formatting/money_parser.dart';
import '../domain/order.dart';
import '../domain/order_line.dart';
import '../domain/order_repository.dart';
import '../domain/order_status.dart';
import '../domain/order_status_change.dart';
import '../domain/order_summary.dart';
import '../domain/price_changed_exception.dart';

/// Siparis API'si: liste, detay, olusturma (idempotency) ve durum gecisi.
/// API tutarlari metin olarak gonderir (D-030); uygulama icinde kurus int.
class ApiOrderRepository implements OrderRepository {
  ApiOrderRepository(this._dio);

  final Dio _dio;

  @override
  Future<OrderPage> getOrders(
      {int page = 1, int pageSize = 20, OrderStatus? status}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/orders',
      queryParameters: {
        'page': page,
        'pageSize': pageSize,
        if (status != null) 'status': status.apiName,
      },
    );
    final json = response.data!;
    return OrderPage(
      items: [
        for (final item in (json['items'] as List<dynamic>? ?? []))
          _summaryFromJson(item as Map<String, dynamic>),
      ],
      page: json['page'] as int,
      pageSize: json['pageSize'] as int,
      totalCount: json['totalCount'] as int,
    );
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
    required String idempotencyKey,
    String? note,
    int? expectedTotalKurus,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/orders',
        data: {
          'customerId': int.parse(customerId),
          'note': note,
          'idempotencyKey': idempotencyKey,
          // Siparise yazilmaz; sunucu kendi fiyatiyla hesaplar ve yalnizca
          // karsilastirir.
          if (expectedTotalKurus != null)
            'expectedGrandTotal': kurusToApi(expectedTotalKurus),
          'items': [
            for (final line in lines)
              {'barcode': line.barcode, 'quantity': line.quantity},
          ],
        },
        // 201 yeni, 200 ayni anahtarla onceden acilmis siparis.
        options: Options(validateStatus: (s) => s == 200 || s == 201),
      );
      return _orderFromJson(response.data!);
    } on DioException catch (e) {
      final body = e.response?.data;
      if (body is Map && body['code'] == 'price-changed') {
        throw PriceChangedException(
            parseMoneyToKurus(body['currentGrandTotal']));
      }
      rethrow;
    }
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
        subtotalKurus: _kurusOrNull(json['subtotalExVat']),
        vatKurus: _kurusOrNull(json['vatTotal']),
        grandTotalKurus: _kurusOrNull(json['grandTotal']),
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

  static OrderSummary _summaryFromJson(Map<String, dynamic> json) =>
      OrderSummary(
        id: json['id'].toString(),
        number: json['orderNumber'] as String,
        customerId: json['customerId'].toString(),
        customerName: json['customerTitle'] as String? ?? '',
        status: OrderStatus.fromApi(json['status'] as String),
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
        lineCount: json['lineCount'] as int,
        totalQuantity: json['totalQuantity'] as int,
        grandTotalKurus: parseMoneyToKurus(json['grandTotal']),
      );

  static int? _kurusOrNull(Object? value) =>
      value == null ? null : parseMoneyToKurus(value);

  static OrderLine _lineFromJson(Map<String, dynamic> json) => OrderLine(
        barcode: json['barcode'] as String,
        productName: json['productName'] as String? ?? '',
        quantity: json['quantity'] as int,
        unitPriceKurus: parseMoneyToKurus(json['unitPriceExVat']),
        vatRate: (json['vatRate'] as num).round(),
        discountRate: (json['discountRate'] as num?)?.toDouble() ?? 0,
        lineDiscountKurus: _kurusOrNull(json['lineDiscount']),
        lineTotalKurus: _kurusOrNull(json['lineTotalExVat']),
        lineVatKurus: _kurusOrNull(json['lineVat']),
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
        authorizedByName: json['authorizedByName'] as String?,
      );
}
