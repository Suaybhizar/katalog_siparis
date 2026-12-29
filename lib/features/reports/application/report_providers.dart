import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/formatting/istanbul_time.dart';
import '../../../core/network/api_client.dart';
import '../data/api_report_repository.dart';
import '../data/fake_report_repository.dart';
import '../domain/order_summary_report.dart';
import '../domain/report_repository.dart';
import '../domain/sales_reports.dart';

final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  if (Env.useFakeApi) {
    return FakeReportRepository(clock: ref.watch(reportClockProvider));
  }
  return ApiReportRepository(ref.watch(dioProvider));
});

/// Saat; testte sabitlenir.
final reportClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

/// Seçili aralık; varsayılan son 7 gün (bugün dahil, Istanbul). Ekrandan
/// çıkınca sıfırlanır.
final orderSummaryRangeProvider =
    StateProvider.autoDispose<ReportDateRange>((ref) {
  final today = istanbulDateOf(ref.watch(reportClockProvider)());
  return ReportDateRange(
    from: today.subtract(const Duration(days: 6)),
    to: today,
  );
});

/// Sipariş özetinde grafik ve tablo: false gün gün, true ay ay.
final orderSummaryMonthlyProvider =
    StateProvider.autoDispose<bool>((ref) => false);

final orderSummaryProvider =
    FutureProvider.autoDispose<OrderSummaryReport>((ref) {
  final range = ref.watch(orderSummaryRangeProvider);
  return ref.watch(reportRepositoryProvider).getOrderSummary(range);
});

/// Satış raporlarının varsayılan aralığı: son 30 gün (bugün dahil).
ReportDateRange _last30Days(Ref ref) {
  final today = istanbulDateOf(ref.watch(reportClockProvider)());
  return ReportDateRange(
    from: today.subtract(const Duration(days: 29)),
    to: today,
  );
}

final customerSalesRangeProvider =
    StateProvider.autoDispose<ReportDateRange>(_last30Days);

/// Gösterilen kayıt sayısı ("İlk 100'ü göster" ile artar).
final customerSalesLimitProvider =
    StateProvider.autoDispose<int>((ref) => SalesReportLimit.initial);

final customerSalesProvider = FutureProvider.autoDispose<CustomerSalesReport>(
  (ref) => ref.watch(reportRepositoryProvider).getCustomerSales(
        ref.watch(customerSalesRangeProvider),
        limit: ref.watch(customerSalesLimitProvider),
      ),
);

final topProductsRangeProvider =
    StateProvider.autoDispose<ReportDateRange>(_last30Days);

final topProductsSortProvider =
    StateProvider.autoDispose<TopProductSort>((ref) => TopProductSort.amount);

final topProductsLimitProvider =
    StateProvider.autoDispose<int>((ref) => SalesReportLimit.initial);

final topProductsProvider = FutureProvider.autoDispose<TopProductsReport>(
  (ref) => ref.watch(reportRepositoryProvider).getTopProducts(
        ref.watch(topProductsRangeProvider),
        sort: ref.watch(topProductsSortProvider),
        limit: ref.watch(topProductsLimitProvider),
      ),
);
