import 'package:dio/dio.dart';

import '../../../core/formatting/money_parser.dart';
import '../../orders/domain/order_status.dart';
import '../domain/order_summary_report.dart';
import '../domain/report_repository.dart';

/// GET /reports/order-summary. Tutarlar metin (D-030), günler "yyyy-MM-dd".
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
