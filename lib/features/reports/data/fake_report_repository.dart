import 'dart:math';

import '../../../core/formatting/istanbul_time.dart';
import '../../catalog/data/fake_catalog_store.dart';
import '../../orders/domain/order_status.dart';
import '../domain/order_summary_report.dart';
import '../domain/report_repository.dart';
import '../domain/sales_reports.dart';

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
    final statuses = {
      for (final s in OrderStatus.values.skip(1)) s: (count: 0, total: 0),
    };
    for (var i = 0; i < range.dayCount; i++) {
      final day =
          DateTime.utc(range.from.year, range.from.month, range.from.day + i);
      if (day.isAfter(today) || day.weekday == DateTime.sunday) continue;
      final random = Random(day.year * 10000 + day.month * 100 + day.day);
      final created = random.nextInt(7); // 0-6 sipariş
      var count = 0;
      var total = 0;
      for (var n = 0; n < created; n++) {
        final amount = 50000 + random.nextInt(1450000); // 500 ₺ - 15.000 ₺
        final status = statuses.keys.elementAt(random.nextInt(statuses.length));
        final old = statuses[status]!;
        statuses[status] = (count: old.count + 1, total: old.total + amount);
        if (status == OrderStatus.cancelled) continue; // toplama girmez
        count++;
        total += amount;
      }
      if (count == 0) continue;
      days.add(
          DailyOrderTotal(day: day, orderCount: count, grandTotalKurus: total));
    }
    return OrderSummaryReport(
      from: range.from,
      to: range.to,
      days: days,
      totalOrderCount: days.fold(0, (sum, d) => sum + d.orderCount),
      totalGrandTotalKurus: days.fold(0, (sum, d) => sum + d.grandTotalKurus),
      byStatus: [
        for (final e in statuses.entries)
          if (e.value.count > 0)
            StatusOrderTotal(
                status: e.key,
                orderCount: e.value.count,
                grandTotalKurus: e.value.total),
      ],
      months: _byMonth(days),
    );
  }

  static List<MonthlyOrderTotal> _byMonth(List<DailyOrderTotal> days) {
    final months = <DateTime, ({int count, int total})>{};
    for (final d in days) {
      months.update(
        DateTime.utc(d.day.year, d.day.month),
        (m) =>
            (count: m.count + d.orderCount, total: m.total + d.grandTotalKurus),
        ifAbsent: () => (count: d.orderCount, total: d.grandTotalKurus),
      );
    }
    return [
      for (final e in months.entries)
        MonthlyOrderTotal(
            month: e.key,
            orderCount: e.value.count,
            grandTotalKurus: e.value.total),
    ];
  }

  static const _customers = [
    ('C001', 'Güzellik Dünyası Kozmetik'),
    ('C002', 'Işıl Parfümeri'),
    ('C003', 'Anadolu Ecza Deposu'),
    ('C004', 'Çiçek Market'),
  ];

  /// Günün bütün siparişleri tek müşteriye yazılır; toplam sipariş özetiyle
  /// aynı kalır.
  @override
  Future<CustomerSalesReport> getCustomerSales(
    ReportDateRange range, {
    int limit = SalesReportLimit.initial,
  }) async {
    final summary = await getOrderSummary(range);
    final totals = <int, CustomerSales>{};
    for (final d in summary.days) {
      final i = _seed(d.day) % _customers.length;
      final old = totals[i];
      totals[i] = CustomerSales(
        customerId: i + 1,
        code: _customers[i].$1,
        title: _customers[i].$2,
        orderCount: (old?.orderCount ?? 0) + d.orderCount,
        subtotalExVatKurus:
            (old?.subtotalExVatKurus ?? 0) + _exVat(d.grandTotalKurus),
        grandTotalKurus: (old?.grandTotalKurus ?? 0) + d.grandTotalKurus,
      );
    }
    final all = totals.values.toList()
      ..sort((a, b) => b.grandTotalKurus.compareTo(a.grandTotalKurus));
    return CustomerSalesReport(
      customers: all.take(limit).toList(),
      customerCount: all.length,
      totalOrderCount: summary.totalOrderCount,
      totalExVatKurus: all.fold(0, (sum, c) => sum + c.subtotalExVatKurus),
      totalGrandTotalKurus: summary.totalGrandTotalKurus,
    );
  }

  /// Günün tutarı günden türetilen tek ürüne yazılır.
  @override
  Future<TopProductsReport> getTopProducts(
    ReportDateRange range, {
    TopProductSort sort = TopProductSort.amount,
    int limit = SalesReportLimit.initial,
  }) async {
    final summary = await getOrderSummary(range);
    final catalog = FakeCatalogStore().products;
    final totals = <int, TopProduct>{};
    for (final d in summary.days) {
      final seed = _seed(d.day);
      final product = catalog[seed % catalog.length];
      final old = totals[product.id];
      totals[product.id] = TopProduct(
        productId: product.id,
        barcode: product.barcode,
        name: product.name,
        orderCount: (old?.orderCount ?? 0) + d.orderCount,
        quantity: (old?.quantity ?? 0) + d.orderCount * (1 + seed % 24),
        totalExVatKurus:
            (old?.totalExVatKurus ?? 0) + _exVat(d.grandTotalKurus),
      );
    }
    final all = totals.values.toList()
      ..sort((a, b) => switch (sort) {
            TopProductSort.amount =>
              b.totalExVatKurus.compareTo(a.totalExVatKurus),
            TopProductSort.quantity => b.quantity.compareTo(a.quantity),
          });
    return TopProductsReport(
      products: all.take(limit).toList(),
      productCount: all.length,
      totalQuantity: all.fold(0, (sum, p) => sum + p.quantity),
      totalExVatKurus: all.fold(0, (sum, p) => sum + p.totalExVatKurus),
    );
  }

  static int _seed(DateTime day) =>
      Random(day.year * 10000 + day.month * 100 + day.day).nextInt(1 << 20);

  /// %20 KDV hariç tutar.
  static int _exVat(int grandTotalKurus) => (grandTotalKurus * 5 + 3) ~/ 6;
}
