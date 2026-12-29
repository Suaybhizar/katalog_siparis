import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/reports/application/report_providers.dart';
import 'package:katalog_siparis/features/reports/domain/order_summary_report.dart';
import 'package:katalog_siparis/features/reports/domain/report_repository.dart';
import 'package:katalog_siparis/features/reports/domain/sales_reports.dart';
import 'package:katalog_siparis/features/reports/presentation/top_products_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/auth_overrides.dart';

const _phone = Size(400, 800);
const _wide = Size(1280, 800);

/// 23.12.2026 Istanbul 12:00.
DateTime _now() => DateTime.utc(2026, 12, 23, 9);

/// 25 ürün. Tutar (KDV hariç) 1000 * (25 - i) kuruş; adet 10 + (7i mod 25).
/// Tutara göre ilk sırada i=0 (Ürün 1), adete göre ilk sırada i=7 (Ürün 8,
/// 34 adet).
TopProduct _product(int i) => TopProduct(
      productId: i + 1,
      barcode: '8690000${i.toString().padLeft(6, '0')}',
      name: 'Ürün ${i + 1}',
      orderCount: 1,
      quantity: 10 + (7 * i) % 25,
      totalExVatKurus: 1000 * (25 - i),
    );

/// İstekleri kaydeder; sıralamayı ve kayıt sayısını isteğe göre uygular.
class _ProductRepo extends Fake implements ReportRepository {
  _ProductRepo({this.empty = false, this.fail = false});

  final bool empty;
  bool fail;
  final requests =
      <({ReportDateRange range, TopProductSort sort, int limit})>[];

  @override
  Future<TopProductsReport> getTopProducts(
    ReportDateRange range, {
    TopProductSort sort = TopProductSort.amount,
    int limit = SalesReportLimit.initial,
  }) async {
    requests.add((range: range, sort: sort, limit: limit));
    if (fail) throw Exception('ağ');
    if (empty) {
      return const TopProductsReport(
        products: [],
        productCount: 0,
        totalQuantity: 0,
        totalExVatKurus: 0,
      );
    }
    final all = [for (var i = 0; i < 25; i++) _product(i)];
    all.sort((a, b) => switch (sort) {
          TopProductSort.amount =>
            b.totalExVatKurus.compareTo(a.totalExVatKurus),
          TopProductSort.quantity => b.quantity.compareTo(a.quantity),
        });
    return TopProductsReport(
      products: all.take(limit).toList(),
      productCount: all.length,
      totalQuantity: all.fold(0, (s, p) => s + p.quantity),
      totalExVatKurus: all.fold(0, (s, p) => s + p.totalExVatKurus),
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
      home: const TopProductsScreen(),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('varsayilan: son 30 gun, tutara gore, 20 kayit', (tester) async {
    final repo = _ProductRepo();
    await _pump(tester, repo);

    expect(repo.requests, hasLength(1));
    expect(repo.requests.single.sort, TopProductSort.amount);
    expect(repo.requests.single.limit, 20);
    expect(
        repo.requests.single.range,
        ReportDateRange(
            from: DateTime.utc(2026, 11, 24), to: DateTime.utc(2026, 12, 23)));
    final amount = tester.widget<SegmentedButton<TopProductSort>>(
        find.byType(SegmentedButton<TopProductSort>));
    expect(amount.selected, {TopProductSort.amount});
  });

  testWidgets('tutar sirali satir: ad, barkod, siparis, adet ve tutar',
      (tester) async {
    await _pump(tester, _ProductRepo());

    final first = find.byKey(const Key('ranked-bar-0'));
    expect(find.descendant(of: first, matching: find.text('1. Ürün 1')),
        findsOneWidget);
    expect(find.descendant(of: first, matching: find.text('₺250,00')),
        findsOneWidget);
    expect(
        find.descendant(
            of: first,
            matching: find.text('8690000000000 · 1 sipariş · 10 adet')),
        findsOneWidget);
    expect(find.byKey(const Key('ranked-bar-20')), findsNothing);

    final total = tester.widget<Text>(find.byKey(const Key('report-total')));
    expect(total.data, '₺3.250,00');
  });

  testWidgets('Adet secilince adete gore yeni istek ve deger "N adet" olur',
      (tester) async {
    final repo = _ProductRepo();
    await _pump(tester, repo);

    await tester.tap(find.text('Adet'));
    await tester.pumpAndSettle();

    expect(repo.requests.last.sort, TopProductSort.quantity);
    expect(repo.requests.last.limit, 20);
    final first = find.byKey(const Key('ranked-bar-0'));
    expect(find.descendant(of: first, matching: find.text('1. Ürün 8')),
        findsOneWidget);
    expect(find.descendant(of: first, matching: find.text('34 adet')),
        findsOneWidget);
    expect(
        find.descendant(
            of: first,
            matching: find.text('8690000000007 · 1 sipariş · ₺180,00')),
        findsOneWidget);
  });

  testWidgets('Diger satiri kalan urun sayisi, adet ve tutari toplar',
      (tester) async {
    await _pump(tester, _ProductRepo());

    final other = find.byKey(const Key('ranked-bar-other'));
    expect(find.descendant(of: other, matching: find.text('Diğer 5 ürün')),
        findsOneWidget);
    // Ürün 21-25: 5000+4000+3000+2000+1000 kuruş; adet 25+32+14+21+28.
    expect(find.descendant(of: other, matching: find.text('₺150,00')),
        findsOneWidget);
    expect(find.descendant(of: other, matching: find.text('120 adet')),
        findsOneWidget);
  });

  testWidgets('Ilk 100u goster: limit 100 ile yeni istek, sonra dugme yok',
      (tester) async {
    final repo = _ProductRepo();
    await _pump(tester, repo);

    final button = find.text("İlk 100'ü göster");
    await _scrollTo(tester, button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(repo.requests.last.limit, 100);
    expect(find.byKey(const Key('ranked-bar-24')), findsOneWidget);
    expect(find.byKey(const Key('ranked-bar-other')), findsNothing);
    expect(button, findsNothing);
  });

  testWidgets('hazir aralik secilince yeni istek yapilir', (tester) async {
    final repo = _ProductRepo();
    await _pump(tester, repo);

    await tester.tap(find.text('Bu ay'));
    await tester.pumpAndSettle();

    expect(
        repo.requests.last.range,
        ReportDateRange(
            from: DateTime.utc(2026, 12, 1), to: DateTime.utc(2026, 12, 23)));
    expect(repo.requests.last.sort, TopProductSort.amount);
  });

  testWidgets('urun yoksa bos durum', (tester) async {
    await _pump(tester, _ProductRepo(empty: true));

    expect(find.text('Bu aralıkta sipariş yok'), findsOneWidget);
    expect(find.byKey(const Key('report-total')), findsNothing);
  });

  testWidgets('hata gosterilir ve Tekrar dene raporu yeniden ister',
      (tester) async {
    final repo = _ProductRepo(fail: true);
    await _pump(tester, repo);

    expect(find.text('Rapor yüklenemedi'), findsOneWidget);

    repo.fail = false;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-total')), findsOneWidget);
  });

  for (final size in const [_phone, _wide]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('${size.width.toInt()} px, yazi olcegi $scale: tasma yok',
          (tester) async {
        await _pump(tester, _ProductRepo(), size: size, textScale: scale);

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
