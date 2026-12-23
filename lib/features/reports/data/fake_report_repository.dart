import 'dart:math';

import '../../../core/formatting/istanbul_time.dart';
import '../domain/order_summary_report.dart';
import '../domain/report_repository.dart';

/// Sahte rapor: her gün için günden türetilen (her açılışta aynı) örnek
/// sayılar. Pazar günleri ve bugünden sonraki günler siparişsiz.
class FakeReportRepository implements ReportRepository {
  FakeReportRepository({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  @override
  Future<OrderSummaryReport> getOrderSummary(ReportDateRange range) async {
    final error = range.error;
    if (error != null) throw ArgumentError(error);

    final today = istanbulDateOf(_clock());
    final days = <DailyOrderTotal>[];
    for (var i = 0; i < range.dayCount; i++) {
      final day =
          DateTime.utc(range.from.year, range.from.month, range.from.day + i);
      if (day.isAfter(today) || day.weekday == DateTime.sunday) continue;
      final random = Random(day.year * 10000 + day.month * 100 + day.day);
      final count = random.nextInt(7); // 0-6 sipariş
      if (count == 0) continue;
      var total = 0;
      for (var n = 0; n < count; n++) {
        total += 50000 + random.nextInt(1450000); // 500 ₺ - 15.000 ₺
      }
      days.add(
          DailyOrderTotal(day: day, orderCount: count, grandTotalKurus: total));
    }
    return OrderSummaryReport(
      from: range.from,
      to: range.to,
      days: days,
      totalOrderCount: days.fold(0, (sum, d) => sum + d.orderCount),
      totalGrandTotalKurus: days.fold(0, (sum, d) => sum + d.grandTotalKurus),
    );
  }
}
