import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatting/price_format.dart';
import '../../../core/theme/app_tokens.dart';
import '../application/order_providers.dart';
import '../domain/order.dart';
import 'date_text.dart';
import 'widgets/order_status_actions.dart';
import 'widgets/order_status_history.dart';

class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(orderByIdProvider(orderId));
    final title = order.valueOrNull?.displayNumber ?? orderId;
    return Scaffold(
      appBar: AppBar(title: Text('Sipariş $title')),
      // Durum degisince detay yenilenir; eski veri ekranda kalsin.
      body: order.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) =>
            Center(child: Text(orderActionErrorMessage(error))),
        data: (order) => order == null
            ? const Center(child: Text('Sipariş bulunamadı'))
            : _OrderDetail(order: order),
      ),
    );
  }
}

/// Telefonda tek sutun (durum ustte); genis ekranda satirlar solda,
/// durum ve gecmis sagda.
class _OrderDetail extends StatelessWidget {
  const _OrderDetail({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= Breakpoints.detailTwoColumn;
      final status = OrderStatusActions(order: order);
      final history = OrderStatusHistory(history: order.history);
      final summary = _OrderSummary(order: order);

      if (!wide) {
        return ListView(
          padding: const EdgeInsets.all(AppSpace.lg),
          children: [
            _Header(order: order),
            const SizedBox(height: AppSpace.lg),
            status,
            const SizedBox(height: AppSpace.lg),
            summary,
            const Divider(height: AppSpace.xxl),
            history,
          ],
        );
      }

      return Center(
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(maxWidth: Breakpoints.detailMaxWidth),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: ListView(
                  padding: const EdgeInsets.all(AppSpace.xl),
                  children: [
                    _Header(order: order),
                    const Divider(height: AppSpace.xxl),
                    summary,
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: ListView(
                  padding: const EdgeInsets.all(AppSpace.xl),
                  children: [
                    status,
                    const SizedBox(height: AppSpace.xl),
                    history,
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(order.customerName, style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpace.xs),
        Text(formatDateTime(order.createdAt), style: theme.textTheme.bodySmall),
        if (order.note != null) ...[
          const SizedBox(height: AppSpace.sm),
          Text('Not: ${order.note}'),
        ],
      ],
    );
  }
}

class _OrderSummary extends StatelessWidget {
  const _OrderSummary({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totals = order.totals;
    return Column(
      children: [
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
        const Divider(height: AppSpace.xxl),
        _row('Ara toplam (KDV hariç)', formatKurus(totals.netKurus)),
        _row('KDV', formatKurus(totals.vatKurus)),
        _row('Genel toplam', formatKurus(totals.grossKurus),
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700)),
      ],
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
