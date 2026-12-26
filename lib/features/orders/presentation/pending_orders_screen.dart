import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/formatting/price_format.dart';
import '../../../core/network/connection_status.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/status_view.dart';
import '../application/cart_controller.dart';
import '../application/order_providers.dart';
import '../application/pending_order_providers.dart';
import '../domain/pending_order.dart';
import 'date_text.dart';

/// Cihazda gonderilmeyi bekleyen siparisler (D-051).
class PendingOrdersScreen extends ConsumerWidget {
  const PendingOrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingOrdersProvider);
    final sending = ref.watch(pendingOrderSenderProvider).sending;
    final hasWaiting = pending.valueOrNull?.any((o) => !o.needsAction) ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Bekleyen siparişler')),
      body: pending.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const StatusView(
          icon: Icons.error_outline_rounded,
          title: 'Bekleyen siparişler okunamadı',
        ),
        data: (orders) => orders.isEmpty
            // Kisa ekranda ve buyuk yazida kaydirilabilir.
            ? Center(
                child: SingleChildScrollView(
                  child: StatusView(
                    icon: Icons.check_circle_outline_rounded,
                    title: 'Bekleyen sipariş yok',
                    actionLabel: 'Siparişlere dön',
                    onAction: () => context.go('/orders'),
                  ),
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpace.lg),
                    children: [
                      if (hasWaiting)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            icon: const Icon(Icons.send_rounded),
                            label: Text(
                                sending ? 'Gönderiliyor…' : 'Şimdi gönder'),
                            onPressed:
                                sending ? null : () => _sendNow(context, ref),
                          ),
                        ),
                      for (final order in orders)
                        Padding(
                          key: ValueKey(order.idempotencyKey),
                          padding: const EdgeInsets.only(bottom: AppSpace.md),
                          child:
                              _PendingOrderCard(order: order, locked: sending),
                        ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Future<void> _sendNow(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(pendingOrderSenderProvider.notifier).flush();
    if (context.mounted && !ref.read(connectionProvider)) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Bağlantı yok; sipariş beklemeye devam ediyor.'),
      ));
    }
  }
}

class _PendingOrderCard extends ConsumerWidget {
  const _PendingOrderCard({required this.order, required this.locked});

  final PendingOrder order;

  /// Gonderim surerken siparis degistirilemez.
  final bool locked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final sender = ref.read(pendingOrderSenderProvider.notifier);
    final newTotal = order.serverTotalKurus;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(order.customerName, style: theme.textTheme.titleMedium),
            Text(
              '${formatDateTime(order.createdAt)} · '
              '${order.lines.length} ürün · ${order.quantity} adet',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpace.sm),
            for (final line in order.lines)
              Text('${line.quantity} × ${line.productName}'),
            if (order.note case final note?) Text('Not: $note'),
            const SizedBox(height: AppSpace.sm),
            ...switch (order.status) {
              PendingOrderStatus.waiting => [
                  Text('Toplam: ${formatKurus(order.expectedTotalKurus)}'),
                  Text(order.maybeSent
                      ? 'Yanıt alınamadı; sipariş ulaşmış olabilir. Bağlantı '
                          'gelince kontrol edilir, iki kez açılmaz.'
                      : 'Bağlantı gelince gönderilecek.'),
                ],
              PendingOrderStatus.priceChanged => [
                  Text(
                    'Fiyatlar değişti, onayınız gerekiyor.',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  Text('Eski toplam: ${formatKurus(order.expectedTotalKurus)}'),
                  if (newTotal != null)
                    Text(
                      'Yeni toplam: ${formatKurus(newTotal)}',
                      style: theme.textTheme.titleSmall,
                    ),
                ],
              PendingOrderStatus.rejected => [
                  Text(
                    'Gönderilemedi: ${order.message ?? ''}',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
            },
            const SizedBox(height: AppSpace.sm),
            Wrap(
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              children: [
                if (order.status == PendingOrderStatus.priceChanged)
                  FilledButton(
                    onPressed:
                        locked ? null : () => sender.approveNewTotal(order),
                    child: const Text('Yeni fiyatla gönder'),
                  ),
                if (order.status == PendingOrderStatus.rejected)
                  FilledButton(
                    onPressed: locked ? null : () => _toCart(context, ref),
                    child: const Text('Sepete al'),
                  ),
                if (order.canDelete)
                  OutlinedButton(
                    onPressed: locked ? null : () => _delete(context, ref),
                    child: const Text('Sil'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await _confirm(
      context,
      title: 'Siparişi sil',
      message: 'Bu sipariş gönderilmeden silinsin mi?',
      action: 'Sil',
    );
    if (ok) await ref.read(pendingOrderSenderProvider.notifier).delete(order);
  }

  Future<void> _toCart(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final sender = ref.read(pendingOrderSenderProvider.notifier);
    if (ref.read(cartProvider).isNotEmpty &&
        !await _confirm(
          context,
          title: 'Sepet dolu',
          message: 'Sepetteki ürünler silinip yerine bu sipariş konsun mu?',
          action: 'Değiştir',
        )) {
      return;
    }
    try {
      final missing = await sender.moveToCart(order);
      if (missing.isNotEmpty) {
        messenger.showSnackBar(SnackBar(
          content: Text('Artık satılmayan ürünler sepete alınmadı: '
              '${missing.join(', ')}'),
        ));
      }
      router.go('/cart');
    } catch (error) {
      messenger.showSnackBar(
          SnackBar(content: Text(orderActionErrorMessage(error))));
    }
  }

  static Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String action,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
}
