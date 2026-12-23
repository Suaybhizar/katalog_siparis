import 'order_summary_report.dart';

abstract interface class ReportRepository {
  /// Geçersiz aralık reddedilir (API: 400).
  Future<OrderSummaryReport> getOrderSummary(ReportDateRange range);
}
