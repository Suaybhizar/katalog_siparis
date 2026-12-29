import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/price_format.dart';
import '../../../core/theme/app_tokens.dart';
import '../application/report_providers.dart';
import '../domain/sales_reports.dart';
import 'widgets/ranked_bar_list.dart';
import 'widgets/report_format.dart';
import 'widgets/report_download.dart';
import 'widgets/report_range_picker.dart';
import 'widgets/report_scaffold.dart';

/// En çok satan ürünler (Admin ve Personel): iptaller hariç, tutara (KDV
/// hariç) veya adete göre sıralı.
class TopProductsScreen extends ConsumerWidget {
  const TopProductsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(topProductsSortProvider);
    final byAmount = sort == TopProductSort.amount;

    RankedBar bar({
      required String title,
      required String detail,
      required int quantity,
      required int exVatKurus,
    }) {
      final amountText = formatKurus(exVatKurus);
      final quantityText = '${formatCount(quantity)} adet';
      return RankedBar(
        title: title,
        subtitle: [
          if (detail.isNotEmpty) detail,
          byAmount ? quantityText : amountText,
        ].join(' · '),
        valueText: byAmount ? amountText : quantityText,
        measure: byAmount ? exVatKurus : quantity,
      );
    }

    return ReportScaffold<TopProductsReport>(
      title: 'En çok satanlar',
      report: ref.watch(topProductsProvider),
      onReload: () => ref.invalidate(topProductsProvider),
      onRefresh: () => ref.refresh(topProductsProvider.future),
      excelFileName: 'en-cok-satanlar.xlsx',
      onDownload: () => downloadReport(
        ref,
        'top-products',
        ref.read(topProductsRangeProvider),
        extra: {'sort': sort.apiValue},
      ),
      filters: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ReportRangePicker(
            range: ref.watch(topProductsRangeProvider),
            onChanged: (range) =>
                ref.read(topProductsRangeProvider.notifier).state = range,
          ),
          const SizedBox(height: AppSpace.md),
          SegmentedButton<TopProductSort>(
            segments: [
              for (final s in TopProductSort.values)
                ButtonSegment(value: s, label: Text(s.label)),
            ],
            selected: {sort},
            onSelectionChanged: (value) =>
                ref.read(topProductsSortProvider.notifier).state = value.single,
          ),
        ],
      ),
      isEmpty: (report) => report.products.isEmpty,
      builder: (report) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportTotal(
            label: 'Toplam (KDV hariç, iptaller hariç)',
            value: formatKurus(report.totalExVatKurus),
            caption: '${formatCount(report.productCount)} ürün · '
                '${formatCount(report.totalQuantity)} adet',
          ),
          const SizedBox(height: AppSpace.lg),
          RankedBarList(
            bars: [
              for (final p in report.products)
                bar(
                  title: p.name,
                  detail: '${p.barcode} · ${formatCount(p.orderCount)} sipariş',
                  quantity: p.quantity,
                  exVatKurus: p.totalExVatKurus,
                ),
            ],
            other: report.otherCount <= 0
                ? null
                : bar(
                    title: 'Diğer ${formatCount(report.otherCount)} ürün',
                    detail: '',
                    quantity: report.otherQuantity,
                    exVatKurus: report.otherExVatKurus,
                  ),
          ),
          if (report.otherCount > 0 &&
              ref.watch(topProductsLimitProvider) < SalesReportLimit.max)
            ShowMoreButton(
              onPressed: () => ref
                  .read(topProductsLimitProvider.notifier)
                  .state = SalesReportLimit.max,
            ),
        ],
      ),
    );
  }
}
