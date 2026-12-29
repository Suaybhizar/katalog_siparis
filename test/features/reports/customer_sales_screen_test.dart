import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/core/formatting/price_format.dart';
import 'package:katalog_siparis/features/reports/application/report_providers.dart';
import 'package:katalog_siparis/features/reports/domain/order_summary_report.dart';
import 'package:katalog_siparis/features/reports/domain/report_repository.dart';
import 'package:katalog_siparis/features/reports/domain/sales_reports.dart';
import 'package:katalog_siparis/features/reports/presentation/customer_sales_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/auth_overrides.dart';

const _phone = Size(400, 800);
const _wide = Size(1280, 800);

/// 23.12.2026 Istanbul 12:00.
DateTime _now() => DateTime.utc(2026, 12, 23, 9);

/// 25 müşteri: sıra i+1, KDV dahil tutar 1000 * (25 - i) kuruş, her biri
/// 2 sipariş. Toplam 325.000 kuruş, 50 sipariş.
CustomerSales _customer(int i) => CustomerSales(
      customerId: i + 1,
      code: 'C${(i + 1).toString().padLeft(3, '0')}',
      title: 'Müşteri ${i + 1}',
      orderCount: 2,
      subtotalExVatKurus: 1000 * (25 - i) * 5 ~/ 6,
      grandTotalKurus: 1000 * (25 - i),
    );

/// İstekleri kaydeder; istenen sayıda (limit) kayıt döner.
class _CustomerRepo extends Fake implements ReportRepository {
  _CustomerRepo({this.empty = false, this.fail = false});

  final bool empty;
  bool fail;
  final requests = <({ReportDateRange range, int limit})>[];

  @override
  Future<CustomerSalesReport> getCustomerSales(
    ReportDateRange range, {
    int limit = SalesReportLimit.initial,
  }) async {
    requests.add((range: range, limit: limit));
    if (fail) throw Exception('ağ');
    if (empty) {
      return const CustomerSalesReport(
        customers: [],
        customerCount: 0,
        totalOrderCount: 0,
        totalExVatKurus: 0,
        totalGrandTotalKurus: 0,
      );
    }
    final all = [for (var i = 0; i < 25; i++) _customer(i)];
    return CustomerSalesReport(
      customers: all.take(limit).toList(),
      customerCount: all.length,
      totalOrderCount: 50,
      totalExVatKurus: all.fold(0, (s, c) => s + c.subtotalExVatKurus),
      totalGrandTotalKurus: 325000,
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
      home: const CustomerSalesScreen(),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('varsayilan son 30 gun ve 20 kayit ile istek yapar',
      (tester) async {
    final repo = _CustomerRepo();
    await _pump(tester, repo);

    expect(repo.requests, hasLength(1));
    expect(repo.requests.single.limit, 20);
    expect(
        repo.requests.single.range,
        ReportDateRange(
            from: DateTime.utc(2026, 11, 24), to: DateTime.utc(2026, 12, 23)));
    expect(find.text('24.11.2026 – 23.12.2026'), findsOneWidget);
    final chip = tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Son 30 gün'));
    expect(chip.selected, isTrue);
    expect(find.text('Müşteri satışları'), findsWidgets);
  });

  testWidgets('satirlar sira, unvan, tutar ve kod/siparis sayisini gosterir',
      (tester) async {
    await _pump(tester, _CustomerRepo());

    final first = find.byKey(const Key('ranked-bar-0'));
    expect(find.descendant(of: first, matching: find.text('1. Müşteri 1')),
        findsOneWidget);
    expect(find.descendant(of: first, matching: find.text('₺250,00')),
        findsOneWidget);
    expect(
        find.descendant(
            of: first,
            matching: find.text(
                'C001 · 2 sipariş · KDV hariç ${formatKurus(1000 * 25 * 5 ~/ 6)}')),
        findsOneWidget);

    final last = find.byKey(const Key('ranked-bar-19'));
    expect(find.descendant(of: last, matching: find.text('20. Müşteri 20')),
        findsOneWidget);
    expect(find.descendant(of: last, matching: find.text('₺60,00')),
        findsOneWidget);
    expect(find.byKey(const Key('ranked-bar-20')), findsNothing);
  });

  testWidgets('toplam satiri genel toplami ve musteri sayisini gosterir',
      (tester) async {
    await _pump(tester, _CustomerRepo());

    final total = tester.widget<Text>(find.byKey(const Key('report-total')));
    expect(total.data, '₺3.250,00');
    expect(find.textContaining('25 müşteri'), findsOneWidget);
    expect(find.textContaining('50 sipariş'), findsOneWidget);
  });

  testWidgets('listede olmayan musteriler "Diger" satirinda toplanir',
      (tester) async {
    await _pump(tester, _CustomerRepo());

    final other = find.byKey(const Key('ranked-bar-other'));
    expect(find.descendant(of: other, matching: find.text('Diğer 5 müşteri')),
        findsOneWidget);
    // Kalan 5 müşteri: 5000+4000+3000+2000+1000 kuruş, 10 sipariş.
    expect(find.descendant(of: other, matching: find.text('₺150,00')),
        findsOneWidget);
    expect(find.descendant(of: other, matching: find.text('10 sipariş')),
        findsOneWidget);
  });

  testWidgets('Ilk 100u goster: limit 100 ile yeni istek, sonra dugme yok',
      (tester) async {
    final repo = _CustomerRepo();
    await _pump(tester, repo);

    final button = find.text("İlk 100'ü göster");
    await _scrollTo(tester, button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(repo.requests.last.limit, 100);
    expect(repo.requests.last.range, repo.requests.first.range);
    expect(find.byKey(const Key('ranked-bar-24')), findsOneWidget);
    expect(find.byKey(const Key('ranked-bar-other')), findsNothing);
    expect(button, findsNothing);
  });

  testWidgets('hazir aralik secilince yeni istek yapilir', (tester) async {
    final repo = _CustomerRepo();
    await _pump(tester, repo);

    await tester.tap(find.text('Son 7 gün'));
    await tester.pumpAndSettle();

    expect(
        repo.requests.last.range,
        ReportDateRange(
            from: DateTime.utc(2026, 12, 17), to: DateTime.utc(2026, 12, 23)));
    expect(repo.requests.last.limit, 20);
    expect(find.text('17.12.2026 – 23.12.2026'), findsOneWidget);
  });

  testWidgets('siparis yoksa bos durum', (tester) async {
    await _pump(tester, _CustomerRepo(empty: true));

    expect(find.text('Bu aralıkta sipariş yok'), findsOneWidget);
    expect(find.byKey(const Key('report-total')), findsNothing);
  });

  testWidgets('hata gosterilir ve Tekrar dene raporu yeniden ister',
      (tester) async {
    final repo = _CustomerRepo(fail: true);
    await _pump(tester, repo);

    expect(find.text('Rapor yüklenemedi'), findsOneWidget);

    repo.fail = false;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-total')), findsOneWidget);
  });

  testWidgets('Yenile raporu yeniden ister', (tester) async {
    final repo = _CustomerRepo();
    await _pump(tester, repo);

    await tester.tap(find.byTooltip('Yenile'));
    await tester.pumpAndSettle();

    expect(repo.requests, hasLength(2));
  });

  for (final size in const [_phone, _wide]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('${size.width.toInt()} px, yazi olcegi $scale: tasma yok',
          (tester) async {
        await _pump(tester, _CustomerRepo(), size: size, textScale: scale);

        expect(find.byKey(const Key('report-total')), findsOneWidget);
        expect(find.byKey(const Key('ranked-bar-0')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}

/// Düğmeyi liste alanının içine kaydırır. `ensureVisible` ve
/// `dragUntilVisible` bu düzende yetmiyor (biri kaydırmıyor, öteki yalnızca
/// ağaçta olmasına bakıyor).
Future<void> _scrollTo(WidgetTester tester, Finder button) async {
  final list = find.byType(ListView);
  for (var i = 0; i < 30; i++) {
    if (tester.getRect(button).bottom <= tester.getRect(list).bottom) return;
    await tester.drag(list, const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  fail('"İlk 100\'ü göster" düğmesi ekrana kaydırılamadı');
}
