import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/orders/domain/order_status.dart';
import 'package:katalog_siparis/features/reports/data/api_report_repository.dart';
import 'package:katalog_siparis/features/reports/data/fake_report_repository.dart';
import 'package:katalog_siparis/features/reports/domain/order_summary_report.dart';

void main() {
  group('ReportDateRange', () {
    test('gunleri saatsiz UTC alanlarina cevirir ve iki ucu sayar', () {
      final range = ReportDateRange(
          from: DateTime(2026, 12, 1, 15), to: DateTime(2026, 12, 23));
      expect(range.from, DateTime.utc(2026, 12, 1));
      expect(range.dayCount, 23);
      expect(range.error, isNull);
    });

    test('ters ve 366 gunden uzun aralik gecersiz', () {
      expect(
          ReportDateRange(
                  from: DateTime.utc(2026, 12, 5),
                  to: DateTime.utc(2026, 12, 4))
              .error,
          isNotNull);
      expect(
          ReportDateRange(
                  from: DateTime.utc(2026, 1, 1), to: DateTime.utc(2027, 1, 1))
              .error,
          isNull,
          reason: '366 gün');
      expect(
          ReportDateRange(
                  from: DateTime.utc(2026, 1, 1), to: DateTime.utc(2027, 1, 2))
              .error,
          isNotNull);
    });
  });

  test('API yaniti kurusa ve gunlere cevrilir', () {
    final report = ApiReportRepository.parseOrderSummary({
      'from': '2026-12-01',
      'to': '2026-12-03',
      'days': [
        {'date': '2026-12-01', 'orderCount': 2, 'grandTotal': '120.10'},
        {'date': '2026-12-03', 'orderCount': 1, 'grandTotal': '5.25'},
      ],
      'totalOrderCount': 3,
      'totalGrandTotal': '125.35',
      'byStatus': [
        {'status': 'Submitted', 'orderCount': 3, 'grandTotal': '125.35'},
        {'status': 'Cancelled', 'orderCount': 1, 'grandTotal': '9.90'},
      ],
    });

    expect(report.from, DateTime.utc(2026, 12, 1));
    expect(report.to, DateTime.utc(2026, 12, 3));
    expect(report.days.map((d) => d.day),
        [DateTime.utc(2026, 12, 1), DateTime.utc(2026, 12, 3)]);
    expect(report.days.first.orderCount, 2);
    expect(report.days.first.grandTotalKurus, 12010);
    expect(report.totalOrderCount, 3);
    expect(report.totalGrandTotalKurus, 12535);
    expect(
        report.byStatus.map((s) => (s.status, s.orderCount, s.grandTotalKurus)),
        [(OrderStatus.submitted, 3, 12535), (OrderStatus.cancelled, 1, 990)]);
  });

  test('API tarih bicimi', () {
    expect(formatApiDate(DateTime.utc(2026, 3, 7)), '2026-03-07');
    expect(parseApiDate('2026-03-07'), DateTime.utc(2026, 3, 7));
  });

  group('FakeReportRepository', () {
    // 23.12.2026 Carsamba, Istanbul 12:00.
    final repo =
        FakeReportRepository(clock: () => DateTime.utc(2026, 12, 23, 9));
    final range = ReportDateRange(
        from: DateTime.utc(2026, 11, 1), to: DateTime.utc(2026, 12, 31));

    test('her cagrida ayni; pazar ve gelecek gun yok; toplamlar tutarli',
        () async {
      final a = await repo.getOrderSummary(range);
      final b = await repo.getOrderSummary(range);

      expect(a.days, isNotEmpty);
      expect(a.days.map((d) => (d.day, d.orderCount, d.grandTotalKurus)),
          b.days.map((d) => (d.day, d.orderCount, d.grandTotalKurus)));
      for (final d in a.days) {
        expect(d.day.weekday, isNot(DateTime.sunday));
        expect(d.day.isAfter(DateTime.utc(2026, 12, 23)), isFalse);
        expect(d.orderCount, greaterThan(0));
      }
      expect(a.days.map((d) => d.day).toList(),
          [...a.days.map((d) => d.day)]..sort());
      expect(a.totalOrderCount, a.days.fold(0, (s, d) => s + d.orderCount));
      expect(a.totalGrandTotalKurus,
          a.days.fold(0, (s, d) => s + d.grandTotalKurus));
      final active = a.byStatus.where((s) => s.status != OrderStatus.cancelled);
      expect(active.fold(0, (s, x) => s + x.orderCount), a.totalOrderCount);
      expect(active.fold(0, (s, x) => s + x.grandTotalKurus),
          a.totalGrandTotalKurus);
    });

    test('gecersiz araligi reddeder', () {
      expect(
        repo.getOrderSummary(ReportDateRange(
            from: DateTime.utc(2026, 12, 5), to: DateTime.utc(2026, 12, 4))),
        throwsArgumentError,
      );
    });
  });
}
