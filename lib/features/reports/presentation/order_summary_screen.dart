import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/price_format.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../orders/domain/order_status.dart';
import '../application/report_providers.dart';
import '../domain/order_summary_report.dart';
import 'widgets/report_card.dart';
import 'widgets/report_format.dart';
import 'widgets/report_download.dart';
import 'widgets/report_range_picker.dart';
import 'widgets/report_scaffold.dart';
import 'widgets/time_bar_chart.dart';

/// Sipariş özeti (Admin ve Personel): seçilen aralıkta gün gün veya ay ay
/// grafik ve tablo (sipariş sayısı, KDV dahil toplam), genel toplam ve
/// durumlara göre dağılım. İptaller toplama girmez, dağılımda ayrı satırda
/// görünür.
class OrderSummaryScreen extends ConsumerWidget {
  const OrderSummaryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ReportScaffold<OrderSummaryReport>(
      title: 'Sipariş özeti',
      report: ref.watch(orderSummaryProvider),
      onReload: () => ref.invalidate(orderSummaryProvider),
      onRefresh: () => ref.refresh(orderSummaryProvider.future),
      excelFileName: 'siparis-ozeti.xlsx',
      onDownload: () => downloadReport(
        ref,
        'order-summary',
        ref.read(orderSummaryRangeProvider),
      ),
      filters: ReportRangePicker(
        range: ref.watch(orderSummaryRangeProvider),
        onChanged: (range) =>
            ref.read(orderSummaryRangeProvider.notifier).state = range,
      ),
      isEmpty: (report) => report.days.isEmpty && report.byStatus.isEmpty,
      builder: (report) => _ReportBody(report: report),
    );
  }
}

class _ReportBody extends ConsumerWidget {
  const _ReportBody({required this.report});

  final OrderSummaryReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final heading = Theme.of(context).textTheme.titleMedium;
    final monthly = ref.watch(orderSummaryMonthlyProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (report.days.isNotEmpty) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Günlük')),
                ButtonSegment(value: true, label: Text('Aylık')),
              ],
              selected: {monthly},
              onSelectionChanged: (value) => ref
                  .read(orderSummaryMonthlyProvider.notifier)
                  .state = value.single,
            ),
          ),
          const SizedBox(height: AppSpace.md),
          ReportCard(
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpace.lg),
                child: TimeBarChart(
                  bars: monthly ? monthlyBars(report) : dailyBars(report),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.xl),
        ],
        if (report.byStatus.isNotEmpty) ...[
          Text('Durumlara göre', style: heading),
          const SizedBox(height: AppSpace.sm),
          _StatusTable(rows: report.byStatus),
          const SizedBox(height: AppSpace.xl),
        ],
        if (report.days.isNotEmpty) ...[
          Text(
            monthly
                ? 'Aylara göre (iptaller hariç)'
                : 'Günlere göre (iptaller hariç)',
            style: heading,
          ),
          const SizedBox(height: AppSpace.sm),
          _ReportTable(report: report, monthly: monthly),
        ],
      ],
    );
  }
}

/// Her durumun sipariş sayısı ve tutarı; iptal kırmızı ve toplam dışı.
class _StatusTable extends StatelessWidget {
  const _StatusTable({required this.rows});

  final List<StatusOrderTotal> rows;

  static String _label(OrderStatus status) => switch (status) {
        OrderStatus.submitted => 'Onay bekleyen (Gönderildi)',
        OrderStatus.cancelled => 'İptal (toplama girmez)',
        _ => status.label,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = theme.textTheme.bodyLarge
        ?.copyWith(fontFeatures: AppTheme.tabularFigures);
    return ReportCard(
      children: [
        _TableRow(
          cells: const ['Durum', 'Sipariş', 'Toplam (KDV dahil)'],
          style:
              theme.textTheme.labelLarge?.copyWith(color: AppColors.inkMuted),
        ),
        for (final r in rows) ...[
          const Divider(height: 1, color: AppColors.line),
          _TableRow(
            key: Key('order-summary-status-${r.status.name}'),
            cells: [
              _label(r.status),
              '${r.orderCount}',
              formatKurus(r.grandTotalKurus),
            ],
            style: r.status == OrderStatus.cancelled
                ? body?.copyWith(color: theme.colorScheme.error)
                : body,
          ),
        ],
      ],
    );
  }
}

class _ReportTable extends StatelessWidget {
  const _ReportTable({required this.report, required this.monthly});

  final OrderSummaryReport report;
  final bool monthly;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final header = textTheme.labelLarge?.copyWith(color: AppColors.inkMuted);
    final body =
        textTheme.bodyLarge?.copyWith(fontFeatures: AppTheme.tabularFigures);
    final total = textTheme.titleMedium?.copyWith(
      color: AppColors.plum,
      fontFeatures: AppTheme.tabularFigures,
    );

    final rows = monthly
        ? [
            for (final m in report.months)
              (formatMonth(m.month), m.orderCount, m.grandTotalKurus),
          ]
        : [
            for (final d in report.days)
              (formatDayWithWeekday(d.day), d.orderCount, d.grandTotalKurus),
          ];

    return ReportCard(
      children: [
        _TableRow(
          cells: [monthly ? 'Ay' : 'Tarih', 'Sipariş', 'Toplam (KDV dahil)'],
          style: header,
        ),
        const Divider(height: 1, color: AppColors.line),
        for (final (label, count, kurus) in rows) ...[
          _TableRow(
            cells: [label, '$count', formatKurus(kurus)],
            style: body,
          ),
          const Divider(height: 1, color: AppColors.line),
        ],
        ColoredBox(
          color: AppColors.plumSoft,
          child: _TableRow(
            key: const Key('order-summary-total'),
            cells: [
              'Genel toplam',
              '${report.totalOrderCount}',
              formatKurus(report.totalGrandTotalKurus),
            ],
            style: total,
          ),
        ),
      ],
    );
  }
}

/// Üç sütun: tarih (geniş), sayı ve tutar (sağa yaslı). Büyük yazıda
/// hücre metni alt satıra iner, taşmaz.
class _TableRow extends StatelessWidget {
  const _TableRow({super.key, required this.cells, this.style});

  final List<String> cells;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg, vertical: AppSpace.md),
      child: Row(
        children: [
          Expanded(flex: 5, child: Text(cells[0], style: style)),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            flex: 2,
            child: Text(cells[1], style: style, textAlign: TextAlign.end),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            flex: 5,
            child: Text(cells[2], style: style, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}
