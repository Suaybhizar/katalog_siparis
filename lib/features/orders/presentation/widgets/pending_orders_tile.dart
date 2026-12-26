import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../application/pending_order_providers.dart';

/// Siparisler ekraninin ustunde: cihazda bekleyen siparisler. Yoksa gorunmez.
class PendingOrdersTile extends ConsumerWidget {
  const PendingOrdersTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(pendingOrdersProvider).valueOrNull ?? const [];
    if (orders.isEmpty) return const SizedBox.shrink();
    final actions = ref.watch(pendingActionCountProvider);
    return Material(
      color: AppColors.plumSoft,
      child: ListTile(
        leading: Icon(actions > 0
            ? Icons.error_outline_rounded
            : Icons.schedule_send_outlined),
        title: Text('${orders.length} sipariş gönderilmeyi bekliyor'),
        subtitle: Text(actions > 0
            ? '$actions sipariş için karar vermeniz gerekiyor'
            : 'Bağlantı gelince kendiliğinden gönderilir'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.go('/orders/pending'),
      ),
    );
  }
}
