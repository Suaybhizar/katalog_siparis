import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:katalog_siparis/app.dart';
import 'package:katalog_siparis/core/router/app_router.dart';
import 'package:katalog_siparis/features/admin/presentation/admin_home_screen.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/orders/application/order_providers.dart';
import 'package:katalog_siparis/features/orders/data/fake_order_repository.dart';
import 'package:katalog_siparis/features/orders/domain/order_line.dart';
import 'package:katalog_siparis/features/reports/application/report_providers.dart';
import 'package:katalog_siparis/features/reports/data/fake_report_repository.dart';
import 'package:katalog_siparis/features/reports/domain/order_summary_report.dart';
import 'package:katalog_siparis/features/reports/domain/sales_reports.dart';
import 'package:katalog_siparis/features/reports/presentation/customer_sales_screen.dart';
import 'package:katalog_siparis/features/reports/presentation/order_summary_screen.dart';
import 'package:katalog_siparis/features/reports/presentation/top_products_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/auth_overrides.dart';

const _phone = Size(400, 860);
const _wide = Size(1280, 900);

/// Uygulamayi oturum acik kullaniciyla acar. Tum veri sahte repository'lerden
/// gelir; ag cagrisi yoktur.
Future<GoRouter> _pump(
  WidgetTester tester,
  UserRole role, {
  Size size = _phone,
  FakeOrderRepository? orders,
  FakeReportRepository? reports,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...signedInAs(role),
      productRepositoryProvider.overrideWithValue(FakeProductRepository()),
      customerRepositoryProvider.overrideWithValue(FakeCustomerRepository()),
      orderRepositoryProvider
          .overrideWithValue(orders ?? FakeOrderRepository()),
      reportRepositoryProvider
          .overrideWithValue(reports ?? FakeReportRepository()),
    ],
    child: const App(),
  ));
  await tester.pumpAndSettle();

  return ProviderScope.containerOf(tester.element(find.byType(App)))
      .read(appRouterProvider);
}

String _location(GoRouter router) =>
    router.routeInformationProvider.value.uri.path;

class _CountingReports extends FakeReportRepository {
  int calls = 0;

  @override
  Future<OrderSummaryReport> getOrderSummary(ReportDateRange range) {
    calls++;
    return super.getOrderSummary(range);
  }
}

/// Müşteri satışı ve en çok satanlar istek sayaçları.
class _CountingSalesReports extends FakeReportRepository {
  int customerCalls = 0;
  int topCalls = 0;

  @override
  Future<CustomerSalesReport> getCustomerSales(
    ReportDateRange range, {
    int limit = SalesReportLimit.initial,
  }) {
    customerCalls++;
    return super.getCustomerSales(range, limit: limit);
  }

  @override
  Future<TopProductsReport> getTopProducts(
    ReportDateRange range, {
    TopProductSort sort = TopProductSort.amount,
    int limit = SalesReportLimit.initial,
  }) {
    topCalls++;
    return super.getTopProducts(range, sort: sort, limit: limit);
  }
}

void main() {
  testWidgets('Yönetim sekmesine dönünce açık kalan sipariş özeti yenilenir',
      (tester) async {
    final reports = _CountingReports();
    await _pump(tester, UserRole.admin, reports: reports);
    await tester.tap(find.text('Yönetim'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sipariş özeti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Siparişler'));
    await tester.pumpAndSettle();
    final before = reports.calls;

    await tester.tap(find.text('Yönetim'));
    await tester.pumpAndSettle();

    expect(find.byType(OrderSummaryScreen), findsOneWidget);
    expect(reports.calls, before + 1);
  });

  for (final size in const [_phone, _wide]) {
    testWidgets(
        'admin: Siparişler sekmesine dönünce bayinin yeni siparişi görünür '
        '(${size.width.toInt()} px)', (tester) async {
      final orders = FakeOrderRepository();
      await _pump(tester, UserRole.admin, size: size, orders: orders);
      await tester.tap(find.text('Siparişler'));
      await tester.pumpAndSettle();
      expect(find.text('Henüz sipariş yok'), findsOneWidget);
      await tester.tap(find.text('Katalog').last);
      await tester.pumpAndSettle();

      // Bayi baska cihazdan siparis verdi.
      final order = await orders.submitOrder(
        customerId: 'C001',
        customerName: 'Güzellik Dünyası Kozmetik',
        lines: const [
          OrderLine(
              barcode: '8690000000011',
              productName: 'Krem',
              quantity: 5,
              unitPriceKurus: 7500,
              vatRate: 20),
        ],
        idempotencyKey: 'bayi-1',
      );
      await tester.tap(find.text('Siparişler'));
      await tester.pumpAndSettle();

      expect(find.textContaining(order.number!), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in const [_phone, _wide]) {
    final layout = size == _phone ? 'telefon' : 'geniş ekran';
    final navWidget = size == _phone ? NavigationBar : NavigationRail;

    testWidgets('admin: Yönetim sekmesi görünür ($layout) ve açılır',
        (tester) async {
      final router = await _pump(tester, UserRole.admin, size: size);

      expect(find.byType(navWidget), findsOneWidget);
      expect(find.text('Yönetim'), findsOneWidget);

      await tester.tap(find.text('Yönetim'));
      await tester.pumpAndSettle();

      expect(_location(router), '/admin');
      expect(find.byType(AdminHomeScreen), findsOneWidget);
      expect(find.widgetWithText(AppBar, 'Yönetim'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in const [_phone, _wide]) {
    final layout = size == _phone ? 'telefon' : 'geniş ekran';

    testWidgets('Personel: Yönetim sekmesinde yalnizca üç rapor ($layout)',
        (tester) async {
      final router = await _pump(tester, UserRole.staff, size: size);

      await tester.tap(find.text('Yönetim'));
      await tester.pumpAndSettle();

      expect(_location(router), '/admin');
      for (final title in const [
        'Sipariş özeti',
        'Müşteri satışları',
        'En çok satanlar',
      ]) {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.text('Müşteriler'), findsNothing);
      expect(find.text('Fiyat listeleri'), findsNothing);

      await tester.tap(find.text('Sipariş özeti'));
      await tester.pumpAndSettle();
      expect(_location(router), '/admin/reports/order-summary');
      expect(find.byType(OrderSummaryScreen), findsOneWidget);

      router.go('/admin/customers');
      await tester.pumpAndSettle();
      expect(_location(router), '/');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Personel: üç rapor kartı kendi ekranını açar', (tester) async {
    final router = await _pump(tester, UserRole.staff);
    await tester.tap(find.text('Yönetim'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Müşteri satışları'));
    await tester.pumpAndSettle();
    expect(_location(router), '/admin/reports/customer-sales');
    expect(find.byType(CustomerSalesScreen), findsOneWidget);

    router.go('/admin');
    await tester.pumpAndSettle();
    await tester.tap(find.text('En çok satanlar'));
    await tester.pumpAndSettle();
    expect(_location(router), '/admin/reports/top-products');
    expect(find.byType(TopProductsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Yönetim sekmesine dönünce açık müşteri satışları yenilenir',
      (tester) async {
    final reports = _CountingSalesReports();
    await _pump(tester, UserRole.admin, reports: reports);
    await tester.tap(find.text('Yönetim'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Müşteri satışları'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Siparişler'));
    await tester.pumpAndSettle();
    final before = reports.customerCalls;

    await tester.tap(find.text('Yönetim'));
    await tester.pumpAndSettle();

    expect(find.byType(CustomerSalesScreen), findsOneWidget);
    expect(reports.customerCalls, before + 1);
  });

  testWidgets('Yönetim sekmesine dönünce açık en çok satanlar yenilenir',
      (tester) async {
    final reports = _CountingSalesReports();
    await _pump(tester, UserRole.admin, reports: reports);
    await tester.tap(find.text('Yönetim'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('En çok satanlar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Siparişler'));
    await tester.pumpAndSettle();
    final before = reports.topCalls;

    await tester.tap(find.text('Yönetim'));
    await tester.pumpAndSettle();

    expect(find.byType(TopProductsScreen), findsOneWidget);
    expect(reports.topCalls, before + 1);
  });

  for (final role in const [
    UserRole.salesRep,
    UserRole.dealer,
  ]) {
    for (final size in const [_phone, _wide]) {
      final layout = size == _phone ? 'telefon' : 'geniş ekran';

      testWidgets(
          '${role.label}: Yönetim sekmesi yok ve /admin katalogda kalır ($layout)',
          (tester) async {
        final router = await _pump(tester, role, size: size);

        expect(find.text('Yönetim'), findsNothing);
        expect(find.text('Katalog'), findsWidgets);

        router.go('/admin');
        await tester.pumpAndSettle();

        expect(_location(router), '/');
        expect(find.byType(AdminHomeScreen), findsNothing);
        expect(find.widgetWithText(AppBar, 'Yönetim'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
