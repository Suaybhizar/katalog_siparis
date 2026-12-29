import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/reports/domain/order_summary_report.dart';
import 'package:katalog_siparis/features/reports/presentation/widgets/time_bar_chart.dart';

const _phone = Size(400, 800);
const _wide = Size(1280, 800);

const _plotKey = Key('time-bar-chart-plot');
const _detailKey = Key('time-bar-chart-detail');

/// Gün ve ay dönüşümleri.
void main() {
  group('dailyBars', () {
    test('siparissiz gunleri 0 ile doldurur ve ay sinirini gecer', () {
      final report = OrderSummaryReport(
        from: DateTime.utc(2026, 12, 30),
        to: DateTime.utc(2027, 1, 2),
        days: [
          DailyOrderTotal(
              day: DateTime.utc(2026, 12, 31),
              orderCount: 2,
              grandTotalKurus: 1000),
        ],
        totalOrderCount: 2,
        totalGrandTotalKurus: 1000,
      );

      final bars = dailyBars(report);

      expect(
          bars.map((b) => b.axisLabel), ['30.12', '31.12', '01.01', '02.01']);
      expect(bars.map((b) => b.label), [
        '30.12.2026 Çar',
        '31.12.2026 Per',
        '01.01.2027 Cum',
        '02.01.2027 Cmt',
      ]);
      expect(bars.map((b) => b.orderCount), [0, 2, 0, 0]);
      expect(bars.map((b) => b.kurus), [0, 1000, 0, 0]);
    });
  });

  group('monthlyBars', () {
    test('aradaki bos ayi 0 ile doldurur ve yil sinirini gecer', () {
      final report = OrderSummaryReport(
        from: DateTime.utc(2026, 11, 15),
        to: DateTime.utc(2027, 2, 10),
        days: const [],
        totalOrderCount: 3,
        totalGrandTotalKurus: 2700,
        months: [
          MonthlyOrderTotal(
              month: DateTime.utc(2026, 11),
              orderCount: 2,
              grandTotalKurus: 2000),
          MonthlyOrderTotal(
              month: DateTime.utc(2027, 2),
              orderCount: 1,
              grandTotalKurus: 700),
        ],
      );

      final bars = monthlyBars(report);

      expect(bars.map((b) => b.axisLabel),
          ['Kas 26', 'Ara 26', 'Oca 27', 'Şub 27']);
      expect(bars.map((b) => b.label),
          ['Kasım 2026', 'Aralık 2026', 'Ocak 2027', 'Şubat 2027']);
      expect(bars.map((b) => b.orderCount), [2, 0, 0, 1]);
      expect(bars.map((b) => b.kurus), [2000, 0, 0, 700]);
    });
  });

  group('axisStepKurus', () {
    test('sifir ve kucuk tutarlar 1 ₺ adim', () {
      expect(axisStepKurus(0), 100);
      expect(axisStepKurus(100), 100);
    });

    test('sinir degerlerde adim beklenen katlar', () {
      expect(axisStepKurus(400), 100);
      expect(axisStepKurus(401), 200);
      expect(axisStepKurus(800), 200);
      expect(axisStepKurus(801), 500);
      expect(axisStepKurus(2000), 500);
      expect(axisStepKurus(2001), 1000);
      expect(axisStepKurus(4000), 1000);
      expect(axisStepKurus(4001), 2000);
    });

    test('en fazla 4 aralik ve adim 1, 2 veya 5in 10 kati', () {
      for (final max in const [0, 1, 99, 100, 101, 12345, 999999, 50000000]) {
        final step = axisStepKurus(max);
        expect(max <= step * 4, isTrue, reason: 'maks $max, adım $step');
        var mantissa = step;
        while (mantissa % 10 == 0) {
          mantissa ~/= 10;
        }
        expect([1, 2, 5], contains(mantissa), reason: 'adım $step');
      }
    });
  });

  group('TimeBarChart', () {
    testWidgets('tek cubuk: dokununca ayrinti yazar', (tester) async {
      await _pump(tester, const [
        TimeBar(
          axisLabel: '23.12',
          label: '23.12.2026 Çar',
          orderCount: 1,
          kurus: 50000,
        ),
      ]);

      await tester.tap(find.byKey(_plotKey));
      await tester.pumpAndSettle();

      expect(_detailText(tester), '23.12.2026 Çar · 1 sipariş · ₺500,00');
      expect(tester.takeException(), isNull);
    });

    testWidgets('366 cubuk: yatay kayar, hata yok', (tester) async {
      await _pump(tester, _bars(366), size: _phone);

      expect(find.byKey(_plotKey), findsOneWidget);
      expect(find.byType(Scrollbar), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hepsi 0: cizilir, hata yok', (tester) async {
      await _pump(tester, [
        for (var i = 0; i < 10; i++)
          TimeBar(
            axisLabel: '${i + 1}.12',
            label: '${i + 1}.12.2026',
            orderCount: 0,
            kurus: 0,
          ),
      ]);

      expect(find.byKey(_plotKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('400 px ve yazi olcegi 2.0: tasma yok', (tester) async {
      await _pump(tester, _bars(366), size: _phone, textScale: 2);
      expect(find.byKey(_plotKey), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _pump(tester, _bars(7), size: _phone, textScale: 2);
      expect(find.byKey(_plotKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final size in const [_phone, _wide]) {
      for (final scale in const [1.0, 2.0]) {
        testWidgets('${size.width.toInt()} px, yazi olcegi $scale: tasma yok',
            (tester) async {
          await _pump(tester, _bars(7), size: size, textScale: scale);
          expect(find.byKey(_plotKey), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('Semantics etiketi en yuksek degeri icerir', (tester) async {
      final handle = tester.ensureSemantics();
      // Testin sonunda kapatılır; addTearDown geç kalır.
      await _pump(tester, const [
        TimeBar(
            axisLabel: '21.12',
            label: '21.12.2026 Pzt',
            orderCount: 2,
            kurus: 123456),
        TimeBar(
            axisLabel: '22.12',
            label: '22.12.2026 Sal',
            orderCount: 0,
            kurus: 0),
        TimeBar(
            axisLabel: '23.12',
            label: '23.12.2026 Çar',
            orderCount: 1,
            kurus: 50000),
      ]);

      expect(
        find.bySemanticsLabel(
            RegExp(r'En yüksek: 21\.12\.2026 Pzt, ₺1\.234,56')),
        findsOneWidget,
      );
      handle.dispose();
    });
  });
}

/// Tek gün, siparişli ve siparişsiz günler karışık [count] çubuk.
List<TimeBar> _bars(int count) => [
      for (var i = 0; i < count; i++)
        TimeBar(
          axisLabel: '${i % 28 + 1}.01',
          label: 'Gün ${i + 1}',
          orderCount: i % 3,
          kurus: (i % 3) * 10000 + i,
        ),
    ];

String? _detailText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(_detailKey)).data;

Future<void> _pump(
  WidgetTester tester,
  List<TimeBar> bars, {
  Size size = _phone,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: TimeBarChart(bars: bars),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}
