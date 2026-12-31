import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../domain/order_status_change.dart';
import '../date_text.dart';

/// Durum gecmisi, en yeni ustte: hangi duruma, kim, ne zaman, not.
class OrderStatusHistory extends StatelessWidget {
  const OrderStatusHistory({super.key, required this.history});

  final List<OrderStatusChange> history;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = history.reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Durum geçmişi', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpace.sm),
        if (entries.isEmpty)
          Text('Kayıt yok.', style: theme.textTheme.bodySmall)
        else
          for (final (index, entry) in entries.indexed)
            _HistoryTile(entry: entry, isLatest: index == 0),
      ],
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.entry, required this.isLatest});

  final OrderStatusChange entry;
  final bool isLatest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final title = entry.from == null
        ? 'Oluşturuldu · ${entry.to.label}'
        : '${entry.from!.label} → ${entry.to.label}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Icon(
              isLatest ? Icons.radio_button_checked : Icons.circle_outlined,
              size: 16,
              color: isLatest ? scheme.primary : scheme.outline,
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.bodyMedium),
                Text(
                  '${entry.changedByName} · ${formatDateTime(entry.changedAt)}',
                  style: theme.textTheme.bodySmall,
                ),
                if (entry.authorizedByName case final name?)
                  Text('İzni veren: $name', style: theme.textTheme.bodySmall),
                if (entry.note != null)
                  Text('Not: ${entry.note}', style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
