import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/formatting/istanbul_time.dart';
import 'package:katalog_siparis/features/orders/domain/order_status.dart';
import 'package:katalog_siparis/features/reports/data/api_report_repository.dart';
import 'package:katalog_siparis/features/reports/data/fake_report_repository.dart';
import 'package:katalog_siparis/features/reports/domain/order_summary_report.dart';
import 'package:katalog_siparis/features/reports/domain/sales_reports.dart';

/// Son isteği kaydeden, sabit JSON döndüren sahte sunucu.
class _Server implements HttpClientAdapter {
  _Server(this.body);

  final Object body;
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    last = options;
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType]
    });
  }

  @override
  void close({bool force = false}) {}
}

ApiReportRepository _api(_Server server) => ApiReportRepository(
    Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = server);

final _customerJson = {
  'customers': [
    {
      'customerId': 3,
      'code': 'C003',
      'title': 'Anadolu Ecza Deposu',
      'orderCount': 4,
      'subtotalExVat': '1234.50',
      'grandTotal': '1481.40',
    },
    {
      'customerId': 1,
      'code': 'C001',
      'title': 'Güzellik Dünyası',
      'orderCount': 1,
      'subtotalExVat': '0.05',
      'grandTotal': '0.06',
    },
  ],
  'customerCount': 25,
  'totalOrderCount': 50,
  'totalExVat': '2500.00',
  'totalGrandTotal': '3000.00',
};

final _topJson = {
  'products': [
    {
      'productId': 7,
      'barcode': '8690000000011',
      'name': 'Krem',
      'orderCount': 3,
      'quantity': 120,
      'totalExVat': '1234.50',
    },
    {
      'productId': 9,
      'barcode': '8690000000028',
      'name': 'Şampuan',
      'orderCount': 1,
      'quantity': 5,
      'totalExVat': '10.99',
    },
  ],
  'productCount': 12,
  'totalQuantity': 200,
  'totalExVat': '2000.00',
};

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
      'months': [
        {'month': '2026-12-01', 'orderCount': 3, 'grandTotal': '125.35'},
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
    expect(report.months.map((m) => (m.month, m.orderCount, m.grandTotalKurus)),
        [(DateTime.utc(2026, 12), 3, 12535)]);
  });

  test('API tarih bicimi', () {
    expect(formatApiDate(DateTime.utc(2026, 3, 7)), '2026-03-07');
    expect(parseApiDate('2026-03-07'), DateTime.utc(2026, 3, 7));
  });

  group('müşteri ve en çok satan verisi', () {
    test('müşteri satışları kuruşa çevrilir, diğer toplamları hesaplanır', () {
      final report = ApiReportRepository.parseCustomerSales(_customerJson);

      expect(report.customerCount, 25);
      expect(report.totalOrderCount, 50);
      expect(report.totalExVatKurus, 250000);
      expect(report.totalGrandTotalKurus, 300000);
      final first = report.customers.first;
      expect(first.customerId, 3);
      expect(first.code, 'C003');
      expect(first.title, 'Anadolu Ecza Deposu');
      expect(first.orderCount, 4);
      expect(first.subtotalExVatKurus, 123450);
      expect(first.grandTotalKurus, 148140);
      expect(report.customers.last.grandTotalKurus, 6);

      expect(report.otherCount, 23);
      expect(report.otherOrderCount, 45);
      expect(report.otherGrandTotalKurus, 300000 - 148140 - 6);
    });

    test('en çok satanlar kuruşa çevrilir, diğer toplamları hesaplanır', () {
      final report = ApiReportRepository.parseTopProducts(_topJson);

      expect(report.productCount, 12);
      expect(report.totalQuantity, 200);
      expect(report.totalExVatKurus, 200000);
      expect(report.products.first.productId, 7);
      expect(report.products.first.quantity, 120);
      expect(report.products.first.totalExVatKurus, 123450);
      expect(report.products.last.totalExVatKurus, 1099);

      expect(report.otherCount, 10);
      expect(report.otherQuantity, 200 - 120 - 5);
      expect(report.otherExVatKurus, 200000 - 123450 - 1099);
    });

    test('müşteri raporu istemci: yol, aralık ve limit parametreleri',
        () async {
      final server = _Server(_customerJson);
      final range = ReportDateRange(
          from: DateTime.utc(2026, 11, 24), to: DateTime.utc(2026, 12, 23));

      final report = await _api(server).getCustomerSales(range, limit: 50);

      expect(server.last!.path, '/reports/customer-sales');
      expect(server.last!.queryParameters,
          {'from': '2026-11-24', 'to': '2026-12-23', 'limit': 50});
      expect(report.customerCount, 25);
    });

    test('en çok satanlar istemci: varsayılan tutar sıralı, 20 kayıt',
        () async {
      final server = _Server(_topJson);
      final range = ReportDateRange(
          from: DateTime.utc(2026, 12, 1), to: DateTime.utc(2026, 12, 23));

      await _api(server).getTopProducts(range);
      expect(server.last!.path, '/reports/top-products');
      expect(server.last!.queryParameters, {
        'from': '2026-12-01',
        'to': '2026-12-23',
        'sort': 'amount',
        'limit': 20,
      });

      await _api(server)
          .getTopProducts(range, sort: TopProductSort.quantity, limit: 10);
      expect(server.last!.queryParameters, {
        'from': '2026-12-01',
        'to': '2026-12-23',
        'sort': 'quantity',
        'limit': 10,
      });
    });
  });

  group('sahte satış raporları', () {
    // 23.12.2026 Çarşamba, Istanbul 12:00.
    final repo =
        FakeReportRepository(clock: () => DateTime.utc(2026, 12, 23, 9));
    final range = ReportDateRange(
        from: DateTime.utc(2026, 11, 1), to: DateTime.utc(2026, 12, 31));

    test('müşteri genel toplamı sipariş özeti genel toplamıyla aynı', () async {
      final summary = await repo.getOrderSummary(range);
      final customers = await repo.getCustomerSales(range, limit: 100);

      expect(customers.totalGrandTotalKurus, summary.totalGrandTotalKurus);
      expect(customers.totalOrderCount, summary.totalOrderCount);
      expect(customers.customers.fold(0, (s, c) => s + c.grandTotalKurus),
          summary.totalGrandTotalKurus);
      expect(customers.customerCount, lessThanOrEqualTo(4));
    });

    test('aylar toplamı günler toplamına eşit', () async {
      final summary = await repo.getOrderSummary(range);

      expect(summary.months, isNotEmpty);
      expect(summary.months.fold(0, (s, m) => s + m.orderCount),
          summary.days.fold(0, (s, d) => s + d.orderCount));
      expect(summary.months.fold(0, (s, m) => s + m.grandTotalKurus),
          summary.days.fold(0, (s, d) => s + d.grandTotalKurus));
    });

    test('adete göre sıralama azalan adet verir', () async {
      final top = await repo.getTopProducts(range,
          sort: TopProductSort.quantity, limit: 100);
      final quantities = top.products.map((p) => p.quantity).toList();

      expect(quantities, isNotEmpty);
      expect(quantities,
          orderedEquals(<int>[...quantities]..sort((a, b) => b.compareTo(a))));
    });

    test('tutara göre sıralama azalan tutar verir', () async {
      final top = await repo.getTopProducts(range, limit: 100);
      final amounts = top.products.map((p) => p.totalExVatKurus).toList();

      expect(amounts, isNotEmpty);
      expect(amounts,
          orderedEquals(<int>[...amounts]..sort((a, b) => b.compareTo(a))));
    });

    test('limit listeyi keser, kalanı diğer sayısında kalır', () async {
      final top = await repo.getTopProducts(range, limit: 2);
      expect(top.products, hasLength(2));
      expect(top.productCount, greaterThan(2));
      expect(top.otherCount, top.productCount - 2);

      final customers = await repo.getCustomerSales(range, limit: 2);
      expect(customers.customers, hasLength(2));
      expect(customers.otherCount, customers.customerCount - 2);
    });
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
