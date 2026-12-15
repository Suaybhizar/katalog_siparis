import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatting/price_format.dart';
import '../application/order_providers.dart';
import '../domain/order.dart';
import 'date_text.dart';
import 'widgets/order_status_chip.dart';

class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(orderByIdProvider(orderId));
    return Scaffold(
      appBar: AppBar(title: Text('Sipariş $orderId')),
      body: order.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('Hata: $error')),
        data: (order) => order == null
            ? const Center(child: Text('Sipariş bulunamadı'))
            : _OrderDetail(order: order),
      ),
    );
  }
}

class _OrderDetail extends StatelessWidget {
  const _OrderDetail({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totals = order.totals;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(order.customerName,
                      style: theme.textTheme.titleLarge),
                ),
                OrderStatusChip(status: order.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(formatDateTime(order.createdAt),
                style: theme.textTheme.bodySmall),
            if (order.note != null) ...[
              const SizedBox(height: 8),
              Text('Not: ${order.note}'),
            ],
            const Divider(height: 32),
            for (final line in order.lines)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(line.productName),
                subtitle: Text(
                  '${line.caseCount} koli · ${line.quantity} adet × '
                  '${formatKurus(line.unitPriceKurus)} · KDV %${line.vatRate}',
                ),
                trailing: Text(formatKurus(line.netKurus)),
              ),
            const Divider(height: 32),
            _row('Ara toplam (KDV hariç)', formatKurus(totals.netKurus)),
            _row('KDV', formatKurus(totals.vatKurus)),
            _row('Genel toplam', formatKurus(totals.grossKurus),
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value, {TextStyle? style}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(child: Text(label, style: style)),
            Text(value, style: style),
          ],
        ),
      );
}
