import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/formatting/istanbul_time.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../application/report_providers.dart';
import '../../domain/order_summary_report.dart';
import 'report_format.dart';

/// Aralık düğmesi ve hazır aralıklar. Geçersiz aralık bildirilir, [onChanged]
/// çağrılmaz.
class ReportRangePicker extends ConsumerWidget {
  const ReportRangePicker({
    super.key,
    required this.range,
    required this.onChanged,
  });

  final ReportDateRange range;
  final ValueChanged<ReportDateRange> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = istanbulDateOf(ref.watch(reportClockProvider)());

    void apply(ReportDateRange next) {
      final error = next.error;
      if (error != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(error)));
        return;
      }
      onChanged(next);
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
      if (picked == null || !context.mounted) return;
      apply(ReportDateRange(from: picked.start, to: picked.end));
    }

    final presets = [
      (label: 'Son 7 gün', from: today.subtract(const Duration(days: 6))),
      (label: 'Son 30 gün', from: today.subtract(const Duration(days: 29))),
      (label: 'Bu ay', from: DateTime.utc(today.year, today.month)),
      // Bu ay ve önceki 11 ay; en fazla 366 gün.
      (label: 'Son 12 ay', from: DateTime.utc(today.year, today.month - 11)),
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
                selected: ReportDateRange(from: p.from, to: today) == range,
                onSelected: (_) =>
                    apply(ReportDateRange(from: p.from, to: today)),
              ),
          ],
        ),
      ],
    );
  }
}
