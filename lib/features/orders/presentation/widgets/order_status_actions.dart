import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../auth/application/auth_controller.dart';
import '../../application/order_providers.dart';
import '../../domain/order.dart';
import '../../domain/order_status.dart';
import 'order_status_chip.dart';

/// Mevcut durum ve kullanicinin yapabilecegi sonraki adimlar.
/// Dugmeler sunucunun dondurdugu `allowedTransitions` ile cizilir;
/// rol yalnizca aciklama metnini secer (asil kontrol sunucuda).
class OrderStatusActions extends ConsumerWidget {
  const OrderStatusActions({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final provider = orderStatusControllerProvider(order.id);
    final busy = ref.watch(provider).isLoading;

    ref.listen(provider, (_, next) {
      if (next.hasError && !next.isLoading) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
              SnackBar(content: Text(orderActionErrorMessage(next.error!))));
      }
    });

    final forward =
        order.allowedTransitions.where((s) => s != OrderStatus.cancelled);
    final canCancel = order.allowedTransitions.contains(OrderStatus.cancelled);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                    child: Text('Durum', style: theme.textTheme.titleMedium)),
                OrderStatusChip(status: order.status),
              ],
            ),
            if (order.allowedTransitions.isEmpty) ...[
              const SizedBox(height: AppSpace.sm),
              Text(
                _noActionText(
                  order.status,
                  needsPermission: ref.watch(currentUserProvider
                      .select((u) => u?.role.canHoldOrderPermission ?? false)),
                ),
                style: theme.textTheme.bodySmall,
              ),
            ] else ...[
              const SizedBox(height: AppSpace.md),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.sm,
                children: [
                  for (final status in forward)
                    FilledButton(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48)),
                      onPressed: busy
                          ? null
                          : () => ref.read(provider.notifier).change(status),
                      child: Text(status.actionLabel),
                    ),
                  if (canCancel)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: theme.colorScheme.error,
                      ),
                      onPressed:
                          busy ? null : () => _confirmCancel(context, ref),
                      child: Text(OrderStatus.cancelled.actionLabel),
                    ),
                ],
              ),
              if (busy) ...[
                const SizedBox(height: AppSpace.sm),
                const LinearProgressIndicator(),
              ],
            ],
          ],
        ),
      ),
    );
  }

  static String _noActionText(OrderStatus status,
          {required bool needsPermission}) =>
      switch (status) {
        OrderStatus.delivered => 'Sipariş teslim edildi; başka adım yok.',
        OrderStatus.cancelled => 'Sipariş iptal edildi; başka adım yok.',
        _ when needsPermission =>
          'Sipariş durumunu değiştirme izniniz yok; yöneticinizden izin '
              'isteyin.',
        _ => 'Bu sipariş için yapabileceğiniz bir adım yok.',
      };

  Future<void> _confirmCancel(BuildContext context, WidgetRef ref) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => _CancelDialog(orderNumber: order.displayNumber),
    );
    if (note == null) return; // vazgecildi
    await ref
        .read(orderStatusControllerProvider(order.id).notifier)
        .change(OrderStatus.cancelled, note: note.isEmpty ? null : note);
  }
}

class _CancelDialog extends StatefulWidget {
  const _CancelDialog({required this.orderNumber});

  final String orderNumber;

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.orderNumber} iptal edilsin mi?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('İptal edilen sipariş tekrar açılamaz.'),
          const SizedBox(height: AppSpace.md),
          TextField(
            controller: _note,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'İptal nedeni (isteğe bağlı)',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(_note.text.trim()),
          child: const Text('Siparişi iptal et'),
        ),
      ],
    );
  }
}
