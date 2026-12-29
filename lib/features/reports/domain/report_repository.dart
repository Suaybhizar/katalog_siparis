import 'order_summary_report.dart';
import 'sales_reports.dart';

/// Geçersiz aralık reddedilir (API: 400).
abstract interface class ReportRepository {
  Future<OrderSummaryReport> getOrderSummary(ReportDateRange range);

  Future<CustomerSalesReport> getCustomerSales(
    ReportDateRange range, {
    int limit = SalesReportLimit.initial,
  });

  Future<TopProductsReport> getTopProducts(
    ReportDateRange range, {
    TopProductSort sort = TopProductSort.amount,
    int limit = SalesReportLimit.initial,
  });
}
