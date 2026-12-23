import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/price_format.dart';
import '../../../core/widgets/status_view.dart';
import '../application/order_providers.dart';
import 'date_text.dart';
import 'widgets/order_status_chip.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ordersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Siparişler')),
      body: orders.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => StatusView(
          icon: Icons.cloud_off_rounded,
          title: 'Siparişler yüklenemedi',
          message: '$error',
          actionLabel: 'Tekrar dene',
          onAction: () => ref.invalidate(ordersProvider),
        ),
        data: (list) {
          if (list.isEmpty) {
            return StatusView(
              icon: Icons.receipt_long_outlined,
              title: 'Henüz sipariş yok',
              message: 'Sepetten gönderdiğiniz siparişler burada listelenir.',
              actionLabel: 'Kataloğa git',
              onAction: () => context.go('/'),
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(ordersProvider.future),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final order = list[index];
                    final totals = order.totals;
                    return ListTile(
                      title: Text(
                          '${order.displayNumber} · ${order.customerName}'),
                      subtitle: Text(
                        '${formatDateTime(order.createdAt)} · '
                        '${totals.caseCount} koli',
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(formatKurus(totals.grossKurus)),
                          const SizedBox(height: 4),
                          OrderStatusChip(status: order.status),
                        ],
                      ),
                      onTap: () => context.go('/orders/${order.id}'),
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
