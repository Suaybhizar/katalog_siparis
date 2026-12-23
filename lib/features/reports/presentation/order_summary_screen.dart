import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/istanbul_time.dart';
import '../../../core/formatting/price_format.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/status_view.dart';
import '../../orders/domain/order_status.dart';
import '../application/report_providers.dart';
import '../domain/order_summary_report.dart';

/// Sipariş özeti (Admin ve Personel): seçilen aralıkta gün gün sipariş
/// sayısı ve KDV dahil toplam, genel toplam ve durumlara göre dağılım. İptaller toplama girmez,
/// dağılımda ayrı satırda görünür.
class OrderSummaryScreen extends ConsumerWidget {
  const OrderSummaryScreen({super.key});

  static const _maxWidth = 760.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(orderSummaryProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sipariş özeti'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: report.isLoading
                ? null
                : () => ref.invalidate(orderSummaryProvider),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final padding = constraints.maxWidth >= Breakpoints.medium
              ? AppSpace.xl
              : AppSpace.lg;
          return RefreshIndicator(
            onRefresh: () => ref.refresh(orderSummaryProvider.future),
            child: ListView(
              padding: EdgeInsets.all(padding),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _maxWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _RangePicker(),
                        const SizedBox(height: AppSpace.lg),
                        if (report.isLoading && report.hasValue)
                          const LinearProgressIndicator(minHeight: 2),
                        report.when(
                          skipLoadingOnReload: true,
                          loading: () => const Padding(
                            padding: EdgeInsets.all(AppSpace.xxl),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                          error: (error, _) => StatusView(
                            icon: Icons.cloud_off_rounded,
                            title: 'Rapor yüklenemedi',
                            message: apiErrorMessage(error),
                            actionLabel: 'Tekrar dene',
                            onAction: () =>
                                ref.invalidate(orderSummaryProvider),
                          ),
                          data: (data) => data.days.isEmpty &&
                                  data.byStatus.isEmpty
                              ? const StatusView(
                                  icon: Icons.event_busy_outlined,
                                  title: 'Bu aralıkta sipariş yok',
                                  message: 'Farklı bir tarih aralığı seçin.',
                                )
                              : _ReportBody(report: data),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Aralık düğmesi ve hazır aralıklar.
class _RangePicker extends ConsumerWidget {
  const _RangePicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(orderSummaryRangeProvider);
    final today = istanbulDateOf(ref.watch(reportClockProvider)());

    void apply(ReportDateRange next) {
      final error = next.error;
      if (error != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(error)));
        return;
      }
      ref.read(orderSummaryRangeProvider.notifier).state = next;
    }

    Future<void> pick() async {
      DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);
      final picked = await showDateRangePicker(
        context: context,
        initialDateRange:
            DateTimeRange(start: local(range.from), end: local(range.to)),
        firstDate: DateTime(today.year - 5),
        lastDate: local(today),
        helpText: 'Tarih aralığı',
        saveText: 'Uygula',
        cancelText: 'Vazgeç',
      );
      if (picked == null) return;
      apply(ReportDateRange(from: picked.start, to: picked.end));
    }

    final presets = [
      (
        label: 'Son 7 gün',
        range: ReportDateRange(
            from: today.subtract(const Duration(days: 6)), to: today),
      ),
      (
        label: 'Son 30 gün',
        range: ReportDateRange(
            from: today.subtract(const Duration(days: 29)), to: today),
      ),
      (
        label: 'Bu ay',
        range: ReportDateRange(
            from: DateTime.utc(today.year, today.month), to: today),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton.icon(
          onPressed: pick,
          icon: const Icon(Icons.date_range_outlined),
          label: Text('${formatDay(range.from)} – ${formatDay(range.to)}'),
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
        ),
        const SizedBox(height: AppSpace.sm),
        Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.sm,
          children: [
            for (final p in presets)
              ChoiceChip(
                label: Text(p.label),
                selected: p.range == range,
                onSelected: (_) => apply(p.range),
              ),
          ],
        ),
      ],
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.report});

  final OrderSummaryReport report;

  @override
  Widget build(BuildContext context) {
    final heading = Theme.of(context).textTheme.titleMedium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (report.byStatus.isNotEmpty) ...[
          Text('Durumlara göre', style: heading),
          const SizedBox(height: AppSpace.sm),
          _StatusTable(rows: report.byStatus),
          const SizedBox(height: AppSpace.xl),
        ],
        if (report.days.isNotEmpty) ...[
          Text('Günlere göre (iptaller hariç)', style: heading),
          const SizedBox(height: AppSpace.sm),
          _ReportTable(report: report),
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
    return _TableCard(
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

class _TableCard extends StatelessWidget {
  const _TableCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
}

class _ReportTable extends StatelessWidget {
  const _ReportTable({required this.report});

  final OrderSummaryReport report;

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

    return _TableCard(
      children: [
        _TableRow(
          cells: const ['Tarih', 'Sipariş', 'Toplam (KDV dahil)'],
          style: header,
        ),
        const Divider(height: 1, color: AppColors.line),
        for (final d in report.days) ...[
          _TableRow(
            cells: [
              '${formatDay(d.day)} ${_weekdays[d.day.weekday - 1]}',
              '${d.orderCount}',
              formatKurus(d.grandTotalKurus),
            ],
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

  static const _weekdays = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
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

/// "23.12.2026" (saatsiz gün).
String formatDay(DateTime day) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(day.day)}.${two(day.month)}.${day.year}';
}
