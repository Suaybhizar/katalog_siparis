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

/// Müşteri bazlı satış (Admin ve Personel): iptaller hariç, KDV dahil tutara
/// göre sıralı.
class CustomerSalesScreen extends ConsumerWidget {
  const CustomerSalesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ReportScaffold<CustomerSalesReport>(
      title: 'Müşteri satışları',
      report: ref.watch(customerSalesProvider),
      onReload: () => ref.invalidate(customerSalesProvider),
      onRefresh: () => ref.refresh(customerSalesProvider.future),
      excelFileName: 'musteri-satislari.xlsx',
      onDownload: () => downloadReport(
        ref,
        'customer-sales',
        ref.read(customerSalesRangeProvider),
      ),
      filters: ReportRangePicker(
        range: ref.watch(customerSalesRangeProvider),
        onChanged: (range) =>
            ref.read(customerSalesRangeProvider.notifier).state = range,
      ),
      isEmpty: (report) => report.customers.isEmpty,
      builder: (report) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportTotal(
            label: 'Toplam (KDV dahil, iptaller hariç)',
            value: formatKurus(report.totalGrandTotalKurus),
            caption: '${formatCount(report.customerCount)} müşteri · '
                '${formatCount(report.totalOrderCount)} sipariş · '
                'KDV hariç ${formatKurus(report.totalExVatKurus)}',
          ),
          const SizedBox(height: AppSpace.lg),
          RankedBarList(
            bars: [
              for (final c in report.customers)
                RankedBar(
                  title: c.title,
                  subtitle: '${c.code} · ${formatCount(c.orderCount)} sipariş '
                      '· KDV hariç ${formatKurus(c.subtotalExVatKurus)}',
                  valueText: formatKurus(c.grandTotalKurus),
                  measure: c.grandTotalKurus,
                ),
            ],
            other: report.otherCount <= 0
                ? null
                : RankedBar(
                    title: 'Diğer ${formatCount(report.otherCount)} müşteri',
                    subtitle: '${formatCount(report.otherOrderCount)} sipariş',
                    valueText: formatKurus(report.otherGrandTotalKurus),
                    measure: report.otherGrandTotalKurus,
                  ),
          ),
          if (report.otherCount > 0 &&
              ref.watch(customerSalesLimitProvider) < SalesReportLimit.max)
            ShowMoreButton(
              onPressed: () => ref
                  .read(customerSalesLimitProvider.notifier)
                  .state = SalesReportLimit.max,
            ),
        ],
      ),
    );
  }
}
