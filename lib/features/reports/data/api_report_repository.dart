import 'package:dio/dio.dart';

import '../../../core/formatting/money_parser.dart';
import '../../orders/domain/order_status.dart';
import '../domain/order_summary_report.dart';
import '../domain/report_repository.dart';
import '../domain/sales_reports.dart';

/// GET /reports/... Tutarlar metin (D-030), günler "yyyy-MM-dd".
class ApiReportRepository implements ReportRepository {
  ApiReportRepository(this._dio);

  final Dio _dio;

  @override
  Future<OrderSummaryReport> getOrderSummary(ReportDateRange range) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/reports/order-summary',
      queryParameters: {
        'from': formatApiDate(range.from),
        'to': formatApiDate(range.to),
      },
    );
    return parseOrderSummary(response.data!);
  }

  @override
  Future<CustomerSalesReport> getCustomerSales(
    ReportDateRange range, {
    int limit = SalesReportLimit.initial,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/reports/customer-sales',
      queryParameters: {
        'from': formatApiDate(range.from),
        'to': formatApiDate(range.to),
        'limit': limit,
      },
    );
    return parseCustomerSales(response.data!);
  }

  @override
  Future<TopProductsReport> getTopProducts(
    ReportDateRange range, {
    TopProductSort sort = TopProductSort.amount,
    int limit = SalesReportLimit.initial,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/reports/top-products',
      queryParameters: {
        'from': formatApiDate(range.from),
        'to': formatApiDate(range.to),
        'sort': sort.apiValue,
        'limit': limit,
      },
    );
    return parseTopProducts(response.data!);
  }

  static CustomerSalesReport parseCustomerSales(Map<String, dynamic> json) =>
      CustomerSalesReport(
        customers: [
          for (final c
              in (json['customers'] as List).cast<Map<String, dynamic>>())
            CustomerSales(
              customerId: c['customerId'] as int,
              code: c['code'] as String,
              title: c['title'] as String,
              orderCount: c['orderCount'] as int,
              subtotalExVatKurus: parseMoneyToKurus(c['subtotalExVat']),
              grandTotalKurus: parseMoneyToKurus(c['grandTotal']),
            ),
        ],
        customerCount: json['customerCount'] as int,
        totalOrderCount: json['totalOrderCount'] as int,
        totalExVatKurus: parseMoneyToKurus(json['totalExVat']),
        totalGrandTotalKurus: parseMoneyToKurus(json['totalGrandTotal']),
      );

  static TopProductsReport parseTopProducts(Map<String, dynamic> json) =>
      TopProductsReport(
        products: [
          for (final p
              in (json['products'] as List).cast<Map<String, dynamic>>())
            TopProduct(
              productId: p['productId'] as int,
              barcode: p['barcode'] as String,
              name: p['name'] as String,
              orderCount: p['orderCount'] as int,
              quantity: p['quantity'] as int,
              totalExVatKurus: parseMoneyToKurus(p['totalExVat']),
            ),
        ],
        productCount: json['productCount'] as int,
        totalQuantity: json['totalQuantity'] as int,
        totalExVatKurus: parseMoneyToKurus(json['totalExVat']),
      );

  static OrderSummaryReport parseOrderSummary(Map<String, dynamic> json) =>
      OrderSummaryReport(
        from: parseApiDate(json['from'] as String),
        to: parseApiDate(json['to'] as String),
        days: [
          for (final d in (json['days'] as List).cast<Map<String, dynamic>>())
            DailyOrderTotal(
              day: parseApiDate(d['date'] as String),
              orderCount: d['orderCount'] as int,
              grandTotalKurus: parseMoneyToKurus(d['grandTotal']),
            ),
        ],
        totalOrderCount: json['totalOrderCount'] as int,
        totalGrandTotalKurus: parseMoneyToKurus(json['totalGrandTotal']),
        byStatus: [
          for (final s
              in (json['byStatus'] as List).cast<Map<String, dynamic>>())
            StatusOrderTotal(
              status: OrderStatus.fromApi(s['status'] as String),
              orderCount: s['orderCount'] as int,
              grandTotalKurus: parseMoneyToKurus(s['grandTotal']),
            ),
        ],
        months: [
          for (final m in (json['months'] as List).cast<Map<String, dynamic>>())
            MonthlyOrderTotal(
              month: parseApiDate(m['month'] as String),
              orderCount: m['orderCount'] as int,
              grandTotalKurus: parseMoneyToKurus(m['grandTotal']),
            ),
        ],
      );
}

/// "2026-12-23" (saatsiz gün).
String formatApiDate(DateTime day) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${day.year.toString().padLeft(4, '0')}-${two(day.month)}-'
      '${two(day.day)}';
}

/// "2026-12-23" → `DateTime.utc(2026, 12, 23)`.
DateTime parseApiDate(String text) {
  final parts = text.split('-').map(int.parse).toList();
  return DateTime.utc(parts[0], parts[1], parts[2]);
}
