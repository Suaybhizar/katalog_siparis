import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/formatting/istanbul_time.dart';
import '../../../core/network/api_client.dart';
import '../data/api_report_repository.dart';
import '../data/fake_report_repository.dart';
import '../domain/order_summary_report.dart';
import '../domain/report_repository.dart';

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

final orderSummaryProvider =
    FutureProvider.autoDispose<OrderSummaryReport>((ref) {
  final range = ref.watch(orderSummaryRangeProvider);
  return ref.watch(reportRepositoryProvider).getOrderSummary(range);
});
