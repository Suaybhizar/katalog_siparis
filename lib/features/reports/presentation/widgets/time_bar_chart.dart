import 'dart:math' as math;

import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../../core/formatting/price_format.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/order_summary_report.dart';
import 'report_format.dart';

/// Grafikteki tek çubuk: bir gün veya bir ay.
class TimeBar {
  const TimeBar({
    required this.axisLabel,
    required this.label,
    required this.orderCount,
    required this.kurus,
  });

  /// Eksende: "23.12".
  final String axisLabel;

  /// Ayrıntı satırında: "23.12.2026 Çar".
  final String label;
  final int orderCount;
  final int kurus;
}

/// Aralıktaki her gün; siparişsiz günler 0 olarak yer alır.
List<TimeBar> dailyBars(OrderSummaryReport report) {
  final byDay = {for (final d in report.days) d.day: d};
  return [
    for (var day = report.from;
        !day.isAfter(report.to);
        day = DateTime.utc(day.year, day.month, day.day + 1))
      TimeBar(
        axisLabel: formatDayShort(day),
        label: formatDayWithWeekday(day),
        orderCount: byDay[day]?.orderCount ?? 0,
        kurus: byDay[day]?.grandTotalKurus ?? 0,
      ),
  ];
}

/// Aralığın değdiği her ay; siparişsiz aylar 0 olarak yer alır.
List<TimeBar> monthlyBars(OrderSummaryReport report) {
  final byMonth = {for (final m in report.months) m.month: m};
  return [
    for (var month = DateTime.utc(report.from.year, report.from.month);
        !month.isAfter(report.to);
        month = DateTime.utc(month.year, month.month + 1))
      TimeBar(
        axisLabel: formatMonthShort(month),
        label: formatMonth(month),
        orderCount: byMonth[month]?.orderCount ?? 0,
        kurus: byMonth[month]?.grandTotalKurus ?? 0,
      ),
  ];
}

/// Eksen adımı (kuruş): 1, 2 veya 5'in 10 katları; en fazla 4 aralık, en az
/// 1 ₺.
int axisStepKurus(int maxKurus) {
  var unit = 100;
  while (true) {
    for (final factor in const [1, 2, 5]) {
      if (maxKurus <= unit * factor * 4) return unit * factor;
    }
    unit *= 10;
  }
}

/// Zamana göre KDV dahil toplam, dikey çubuklar. Çubuk çoksa yatay kayar ve
/// en yeni günle açılır. Dokununca veya üzerine gelince ayrıntı üstte yazar;
/// aynı değerler grafiğin altındaki tabloda da vardır.
class TimeBarChart extends StatefulWidget {
  const TimeBarChart({super.key, required this.bars});

  final List<TimeBar> bars;

  @override
  State<TimeBarChart> createState() => _TimeBarChartState();
}

class _TimeBarChartState extends State<TimeBarChart> {
  static const _plotHeight = 180.0;
  static const _minSlot = 14.0;
  static const _scrollbarSpace = 14.0;

  static final _compact = NumberFormat.compact(locale: 'tr_TR');

  final _scroll = ScrollController();
  int? _selected;

  @override
  void didUpdateWidget(TimeBarChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Aralık veya gün/ay değişince eski seçim başka bir çubuğu göstermesin.
    final old = _selected;
    if (old != null &&
        (old >= widget.bars.length ||
            widget.bars[old].label != oldWidget.bars[old].label)) {
      _selected = null;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(double dx, double slot) {
    final index = (dx / slot).floor().clamp(0, widget.bars.length - 1);
    if (index != _selected) setState(() => _selected = index);
  }

  Size _measure(String text, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final size = painter.size;
    painter.dispose();
    return size;
  }

  @override
  Widget build(BuildContext context) {
    final bars = widget.bars;
    if (bars.isEmpty) return const SizedBox.shrink();

    final textTheme = Theme.of(context).textTheme;
    final axisStyle = (textTheme.bodySmall ?? const TextStyle())
        .copyWith(color: AppColors.inkMuted);
    // Eksen yazısı en fazla 1,5 kat büyür; tam değerler tabloda tam ölçekte.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5);

    final maxKurus = bars.fold(0, (m, b) => math.max(m, b.kurus));
    final step = axisStepKurus(maxKurus);
    final tickCount = math.max(1, (maxKurus / step).ceil());
    final top = step * tickCount;
    final ticks = [
      for (var i = 0; i <= tickCount; i++)
        '₺${_compact.format(step * i ~/ 100)}',
    ];

    final tickSizes = [for (final t in ticks) _measure(t, axisStyle, scaler)];
    final labelHeight = tickSizes.first.height;
    final axisWidth =
        tickSizes.fold(0.0, (m, s) => math.max(m, s.width)) + AppSpace.sm;
    final xLabelWidth = _measure(
      bars
          .map((b) => b.axisLabel)
          .reduce((a, b) => a.length >= b.length ? a : b),
      axisStyle,
      scaler,
    ).width;
    // Üstteki eksen etiketinin yarısı çizim alanından taşar.
    final topInset = labelHeight / 2;
    final height =
        topInset + _plotHeight + AppSpace.xs + labelHeight + _scrollbarSpace;

    final best = bars.reduce((a, b) => b.kurus > a.kurus ? b : a);
    final selected = _selected == null ? null : bars[_selected!];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          selected == null
              ? 'Ayrıntı için bir çubuğa dokunun.'
              : '${selected.label} · ${selected.orderCount} sipariş · '
                  '${formatKurus(selected.kurus)}',
          key: const Key('time-bar-chart-detail'),
          style: textTheme.bodyMedium?.copyWith(
            color: selected == null ? AppColors.inkMuted : AppColors.ink,
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Semantics(
          label: 'Çubuk grafik, KDV dahil toplam. ${bars.first.label} ile '
              '${bars.last.label} arası. En yüksek: ${best.label}, '
              '${formatKurus(best.kurus)}. Değerler aşağıdaki tabloda.',
          child: SizedBox(
            height: height,
            child: Row(
              children: [
                SizedBox(
                  width: axisWidth,
                  height: height,
                  child: CustomPaint(
                    painter: _AxisPainter(
                      labels: ticks,
                      style: axisStyle,
                      scaler: scaler,
                      topInset: topInset,
                      plotHeight: _plotHeight,
                    ),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final slot = math.max(
                          _minSlot, constraints.maxWidth / bars.length);
                      final width = slot * bars.length;
                      return Scrollbar(
                        controller: _scroll,
                        thumbVisibility: width > constraints.maxWidth + 0.5,
                        child: SingleChildScrollView(
                          controller: _scroll,
                          scrollDirection: Axis.horizontal,
                          reverse: true, // en yeni gün görünür başlar
                          child: MouseRegion(
                            onHover: (e) => _select(e.localPosition.dx, slot),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapUp: (d) => _select(d.localPosition.dx, slot),
                              child: CustomPaint(
                                key: const Key('time-bar-chart-plot'),
                                size: Size(width, height),
                                painter: _BarsPainter(
                                  bars: bars,
                                  selected: _selected,
                                  topKurus: top,
                                  tickCount: tickCount,
                                  slot: slot,
                                  labelEvery: math.max(
                                      1,
                                      ((xLabelWidth + AppSpace.sm) / slot)
                                          .ceil()),
                                  style: axisStyle,
                                  scaler: scaler,
                                  topInset: topInset,
                                  plotHeight: _plotHeight,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Soldaki tutar ekseni; çubuklar kayarken yerinde kalır.
class _AxisPainter extends CustomPainter {
  _AxisPainter({
    required this.labels,
    required this.style,
    required this.scaler,
    required this.topInset,
    required this.plotHeight,
  });

  final List<String> labels;
  final TextStyle style;
  final TextScaler scaler;
  final double topInset;
  final double plotHeight;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < labels.length; i++) {
      final text = TextPainter(
        text: TextSpan(text: labels[i], style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final y = topInset + plotHeight * (1 - i / (labels.length - 1));
      text.paint(canvas,
          Offset(size.width - AppSpace.sm - text.width, y - text.height / 2));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_AxisPainter old) =>
      old.labels.join('|') != labels.join('|') ||
      old.style != style ||
      old.scaler != scaler;
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.bars,
    required this.selected,
    required this.topKurus,
    required this.tickCount,
    required this.slot,
    required this.labelEvery,
    required this.style,
    required this.scaler,
    required this.topInset,
    required this.plotHeight,
  });

  final List<TimeBar> bars;
  final int? selected;
  final int topKurus;
  final int tickCount;
  final double slot;
  final int labelEvery;
  final TextStyle style;
  final TextScaler scaler;
  final double topInset;
  final double plotHeight;

  static const _maxBarWidth = 24.0;

  @override
  void paint(Canvas canvas, Size size) {
    final baseline = topInset + plotHeight;

    if (selected case final index?) {
      canvas.drawRect(
        Rect.fromLTWH(index * slot, topInset, slot, plotHeight),
        Paint()..color = AppColors.plumSoft,
      );
    }

    final grid = Paint()
      ..color = AppColors.line
      ..strokeWidth = 1;
    for (var i = 0; i <= tickCount; i++) {
      final y = topInset + plotHeight * (1 - i / tickCount);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final fill = Paint()..color = AppColors.plum;
    final barWidth = math.min(_maxBarWidth, slot * 0.7);
    for (var i = 0; i < bars.length; i++) {
      final kurus = bars[i].kurus;
      if (kurus <= 0) continue;
      // Çok küçük ama sıfır olmayan tutar da görünsün.
      final h = math.max(2.0, plotHeight * kurus / topKurus);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(
              i * slot + (slot - barWidth) / 2, baseline - h, barWidth, h),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        fill,
      );
    }

    // Son çubuk hep etiketli; oradan geriye doğru seyreltilir.
    for (var i = bars.length - 1; i >= 0; i -= labelEvery) {
      final text = TextPainter(
        text: TextSpan(text: bars[i].axisLabel, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final x = (i + 0.5) * slot - text.width / 2;
      text.paint(
        canvas,
        Offset(x.clamp(0.0, math.max(0.0, size.width - text.width)),
            baseline + AppSpace.xs),
      );
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.bars != bars ||
      old.selected != selected ||
      old.slot != slot ||
      old.topKurus != topKurus ||
      old.style != style ||
      old.scaler != scaler;
}
