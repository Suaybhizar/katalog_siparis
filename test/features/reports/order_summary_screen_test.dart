import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/orders/domain/order_status.dart';
import 'package:katalog_siparis/features/reports/application/report_providers.dart';
import 'package:katalog_siparis/features/reports/domain/order_summary_report.dart';
import 'package:katalog_siparis/features/reports/domain/report_repository.dart';
import 'package:katalog_siparis/features/reports/presentation/order_summary_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/auth_overrides.dart';

const _phone = Size(400, 800);
const _wide = Size(1280, 800);

/// 23.12.2026 Istanbul 12:00.
DateTime _now() => DateTime.utc(2026, 12, 23, 9);

/// İstekleri kaydeder; boş gün listesi veya hata istenebilir.
class _Repo extends Fake implements ReportRepository {
  _Repo({
    this.empty = false,
    this.fail = false,
    this.byStatus = const [
      StatusOrderTotal(
          status: OrderStatus.submitted, orderCount: 2, grandTotalKurus: 73456),
      StatusOrderTotal(
          status: OrderStatus.approved, orderCount: 1, grandTotalKurus: 100000),
      StatusOrderTotal(
          status: OrderStatus.cancelled, orderCount: 4, grandTotalKurus: 99900),
    ],
  });

  final bool empty;
  List<StatusOrderTotal> byStatus;
  bool fail;
  final requests = <ReportDateRange>[];

  @override
  Future<OrderSummaryReport> getOrderSummary(ReportDateRange range) async {
    requests.add(range);
    if (fail) throw Exception('ağ');
    final days = empty
        ? const <DailyOrderTotal>[]
        : [
            DailyOrderTotal(
                day: DateTime.utc(2026, 12, 21),
                orderCount: 2,
                grandTotalKurus: 123456),
            DailyOrderTotal(
                day: DateTime.utc(2026, 12, 23),
                orderCount: 1,
                grandTotalKurus: 50000),
          ];
    return OrderSummaryReport(
      from: range.from,
      to: range.to,
      days: days,
      totalOrderCount: empty ? 0 : 3,
      totalGrandTotalKurus: empty ? 0 : 173456,
      byStatus: byStatus,
      // Aralık 2026: 3 sipariş, 1.734,56 ₺.
      months: empty
          ? const []
          : [
              MonthlyOrderTotal(
                  month: DateTime.utc(2026, 12),
                  orderCount: 3,
                  grandTotalKurus: 173456),
            ],
    );
  }
}

Future<void> _pump(
  WidgetTester tester,
  ReportRepository repo, {
  Size size = _phone,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...signedInAs(UserRole.staff),
      reportRepositoryProvider.overrideWithValue(repo),
      reportClockProvider.overrideWithValue(_now),
    ],
    child: MaterialApp(
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const OrderSummaryScreen(),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('varsayilan son 7 gun: gun gun tablo ve genel toplam',
      (tester) async {
    final repo = _Repo();
    await _pump(tester, repo);

    expect(
        repo.requests.single,
        ReportDateRange(
            from: DateTime.utc(2026, 12, 17), to: DateTime.utc(2026, 12, 23)));
    expect(find.text('17.12.2026 – 23.12.2026'), findsOneWidget);
    expect(find.text('21.12.2026 Pzt'), findsOneWidget);
    expect(find.text('23.12.2026 Çar'), findsOneWidget);
    expect(find.textContaining('1.234,56'), findsOneWidget);

    final total = find.byKey(const Key('order-summary-total'));
    expect(find.descendant(of: total, matching: find.text('Genel toplam')),
        findsOneWidget);
    expect(
        find.descendant(of: total, matching: find.text('3')), findsOneWidget);
    expect(
        find.descendant(of: total, matching: find.textContaining('1.734,56')),
        findsOneWidget);
    final selected =
        tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Son 7 gün'));
    expect(selected.selected, isTrue);
  });

  testWidgets('hazir aralik secilince rapor yeniden istenir', (tester) async {
    final repo = _Repo();
    await _pump(tester, repo);

    await tester.tap(find.text('Bu ay'));
    await tester.pumpAndSettle();

    expect(
        repo.requests.last,
        ReportDateRange(
            from: DateTime.utc(2026, 12, 1), to: DateTime.utc(2026, 12, 23)));
    expect(find.text('01.12.2026 – 23.12.2026'), findsOneWidget);
  });

  testWidgets('tarih araligi secicisi acilir', (tester) async {
    await _pump(tester, _Repo());

    await tester.tap(find.byIcon(Icons.date_range_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Tarih aralığı'), findsOneWidget);
    expect(find.text('Uygula'), findsOneWidget);
    // Telefonda tam ekran secici: kapatma simgesiyle cikilir.
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.byType(OrderSummaryScreen), findsOneWidget);
  });

  testWidgets('durumlar ayri satirda; iptal toplama girmez', (tester) async {
    await _pump(tester, _Repo());

    void expectRow(String status, String label, String count, String amount) {
      final row = find.byKey(Key('order-summary-status-$status'));
      for (final text in [label, count]) {
        expect(find.descendant(of: row, matching: find.text(text)),
            findsOneWidget);
      }
      expect(find.descendant(of: row, matching: find.textContaining(amount)),
          findsOneWidget);
    }

    expectRow('submitted', 'Onay bekleyen (Gönderildi)', '2', '734,56');
    expectRow('approved', 'Onaylandı', '1', '1.000,00');
    expectRow('cancelled', 'İptal (toplama girmez)', '4', '999,00');
    expect(find.text('Teslim edildi'), findsNothing);
  });

  testWidgets('yalnizca iptal varsa dagilim gorunur, gun tablosu yok',
      (tester) async {
    await _pump(
        tester,
        _Repo(empty: true, byStatus: const [
          StatusOrderTotal(
              status: OrderStatus.cancelled,
              orderCount: 1,
              grandTotalKurus: 5000),
        ]));

    expect(find.text('İptal (toplama girmez)'), findsOneWidget);
    expect(find.text('Bu aralıkta sipariş yok'), findsNothing);
    expect(find.byKey(const Key('order-summary-total')), findsNothing);
  });

  testWidgets('Yenile dugmesi raporu yeniden ister', (tester) async {
    final repo = _Repo();
    await _pump(tester, repo);
    await tester.tap(find.byTooltip('Yenile'));
    await tester.pumpAndSettle();
    expect(repo.requests, hasLength(2));
  });

  testWidgets('siparis yoksa bos durum', (tester) async {
    await _pump(tester, _Repo(empty: true, byStatus: const []));

    expect(find.text('Bu aralıkta sipariş yok'), findsOneWidget);
    expect(find.byKey(const Key('order-summary-total')), findsNothing);
  });

  testWidgets('hata ve tekrar dene', (tester) async {
    final repo = _Repo(fail: true);
    await _pump(tester, repo);

    expect(find.text('Rapor yüklenemedi'), findsOneWidget);

    repo.fail = false;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('order-summary-total')), findsOneWidget);
  });

  testWidgets('aylik secilince ay tablosu ve baslik gorunur, genel toplam ayni',
      (tester) async {
    await _pump(tester, _Repo());

    await tester.tap(find.text('Aylık'));
    await tester.pumpAndSettle();

    expect(find.text('Aralık 2026'), findsOneWidget);
    expect(find.text('Aylara göre (iptaller hariç)'), findsOneWidget);
    expect(find.text('Günlere göre (iptaller hariç)'), findsNothing);
    final total = find.byKey(const Key('order-summary-total'));
    expect(
        find.descendant(of: total, matching: find.text('3')), findsOneWidget);
    expect(
        find.descendant(of: total, matching: find.textContaining('1.734,56')),
        findsOneWidget);
  });

  testWidgets('Son 12 ay araligi 01.01.2026 - 23.12.2026 ile istenir',
      (tester) async {
    final repo = _Repo();
    await _pump(tester, repo);

    await tester.tap(find.text('Son 12 ay'));
    await tester.pumpAndSettle();

    expect(
        repo.requests.last,
        ReportDateRange(
            from: DateTime.utc(2026, 1, 1), to: DateTime.utc(2026, 12, 23)));
    expect(find.text('01.01.2026 – 23.12.2026'), findsOneWidget);
  });

  testWidgets('grafikte cubuga dokununca gun, siparis sayisi ve tutar yazar',
      (tester) async {
    await _pump(tester, _Repo());

    final plot = find.byKey(const Key('time-bar-chart-plot'));
    await tester.ensureVisible(plot);
    await tester.pumpAndSettle();
    final rect = tester.getRect(plot);
    // Son 7 gün: 17.12 ... 23.12; 21.12 beşinci çubuk (dizin 4).
    final slot = rect.width / 7;
    await tester.tapAt(Offset(rect.left + 4.5 * slot, rect.center.dy));
    await tester.pumpAndSettle();

    final detail =
        tester.widget<Text>(find.byKey(const Key('time-bar-chart-detail')));
    expect(detail.data, '21.12.2026 Pzt · 2 sipariş · ₺1.234,56');
  });

  testWidgets('yalnizca iptal varsa zaman grafigi yok', (tester) async {
    await _pump(
        tester,
        _Repo(empty: true, byStatus: const [
          StatusOrderTotal(
              status: OrderStatus.cancelled,
              orderCount: 1,
              grandTotalKurus: 5000),
        ]));

    expect(find.byKey(const Key('time-bar-chart-plot')), findsNothing);
    expect(find.byKey(const Key('time-bar-chart-detail')), findsNothing);
    expect(find.text('Aylık'), findsNothing);
  });

  for (final size in const [_phone, _wide]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('${size.width.toInt()} px, yazi olcegi $scale: tasma yok',
          (tester) async {
        await _pump(tester, _Repo(), size: size, textScale: scale);

        expect(find.text('Genel toplam'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
