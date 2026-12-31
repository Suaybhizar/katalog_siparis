import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/excel/excel_transfer.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/catalog/presentation/admin/product_admin_list_screen.dart';
import 'package:katalog_siparis/features/customers/presentation/admin/customer_admin_list_screen.dart';
import 'package:katalog_siparis/features/orders/application/order_providers.dart';
import 'package:katalog_siparis/features/orders/domain/order_status.dart';
import 'package:katalog_siparis/features/orders/presentation/orders_screen.dart';
import 'package:katalog_siparis/features/pricing/presentation/price_list_items_screen.dart';
import 'package:katalog_siparis/features/reports/application/report_providers.dart';
import 'package:katalog_siparis/features/reports/domain/sales_reports.dart';
import 'package:katalog_siparis/features/reports/presentation/customer_sales_screen.dart';
import 'package:katalog_siparis/features/reports/presentation/order_summary_screen.dart';
import 'package:katalog_siparis/features/reports/presentation/top_products_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';

/// 23.12.2026 Istanbul 00:30; UTC'de hala 22 Aralik.
DateTime _now() => DateTime.utc(2026, 12, 22, 21, 30);

typedef _Request = (String path, Map<String, dynamic>? query);

/// Ekranlar sahte repository'lerle acilir; yalnizca indirme izlenir.
Future<List<_Request>> _pump(WidgetTester tester, Widget screen,
    {List<Override> overrides = const []}) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final requests = <_Request>[];
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...fakeApi(),
      clockProvider.overrideWithValue(_now),
      reportClockProvider.overrideWithValue(_now),
      excelExporterProvider.overrideWithValue((path, {query}) async {
        requests.add((path, query));
        return Uint8List(1);
      }),
      excelSaverProvider.overrideWithValue((_, __) async => true),
      ...overrides,
    ],
    child: MaterialApp(home: screen),
  ));
  await tester.pumpAndSettle();
  return requests;
}

void main() {
  final download = find.byIcon(Icons.download_rounded);

  Future<void> tapDownload(WidgetTester tester) async {
    await tester.tap(download);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  for (final (screen, path) in const [
    (ProductAdminListScreen(), 'products.xlsx'),
    (PriceListItemsScreen(priceListId: 1), 'price-lists/1.xlsx'),
    (CustomerAdminListScreen(), 'customers.xlsx'),
  ]) {
    testWidgets('${screen.runtimeType}: $path indirilir', (tester) async {
      final requests = await _pump(tester, screen);
      await tapDownload(tester);
      expect(requests.single.$1, path);
      expect(find.textContaining('kaydedildi.'), findsOneWidget);
    });
  }

  testWidgets('raporlar ekrandaki aralikla indirilir', (tester) async {
    var requests = await _pump(tester, const OrderSummaryScreen());
    await tapDownload(tester);
    expect(requests.single.$1, 'reports/order-summary.xlsx');
    expect(requests.single.$2, {'from': '2026-12-17', 'to': '2026-12-23'});

    await tester.pumpWidget(const SizedBox());
    requests = await _pump(tester, const CustomerSalesScreen());
    await tapDownload(tester);
    expect(requests.single.$1, 'reports/customer-sales.xlsx');
    expect(requests.single.$2, {'from': '2026-11-24', 'to': '2026-12-23'});

    await tester.pumpWidget(const SizedBox());
    requests = await _pump(tester, const TopProductsScreen(), overrides: [
      topProductsSortProvider.overrideWith((ref) => TopProductSort.quantity),
    ]);
    await tapDownload(tester);
    expect(requests.single.$1, 'reports/top-products.xlsx');
    expect(requests.single.$2,
        {'from': '2026-11-24', 'to': '2026-12-23', 'sort': 'quantity'});
  });

  /// Dugme kilitliyken gosterge doner; pumpAndSettle bitmez.
  Future<void> openPicker(WidgetTester tester) async {
    await tester.tap(download);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('siparisler: tarih secilir, durum filtresi gonderilir',
      (tester) async {
    final requests = await _pump(tester, const OrdersScreen(), overrides: [
      orderStatusFilterProvider.overrideWith((ref) => OrderStatus.approved),
    ]);
    await openPicker(tester);
    expect(requests, isEmpty, reason: 'once tarih sorulur');

    await tester.tap(find.text('İndir'));
    await tester.pumpAndSettle();
    expect(requests.single.$1, 'orders.xlsx');
    expect(requests.single.$2,
        {'from': '2026-11-24', 'to': '2026-12-23', 'status': 'Approved'});
  });

  testWidgets('siparisler: tarih secmekten vazgecilirse istek gitmez',
      (tester) async {
    final requests = await _pump(tester, const OrdersScreen());
    await openPicker(tester);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(requests, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
  });
}
