import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/price_format.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/status_view.dart';
import '../../auth/application/auth_controller.dart';
import '../../customers/application/customer_providers.dart';
import '../../catalog/domain/price_source.dart';
import '../../customers/presentation/widgets/own_customer_status.dart';
import '../../customers/presentation/widgets/selected_customer_button.dart';
import '../application/cart_controller.dart';
import '../application/order_providers.dart';
import 'widgets/quantity_stepper.dart';

class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = ref.watch(cartLinesProvider);
    final dealer = ref.watch(currentUserProvider)?.role.isDealer ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sepet'),
        actions: [
          if (!dealer) const SelectedCustomerButton(),
          if (ref.watch(cartProvider).isNotEmpty)
            IconButton(
              tooltip: 'Sepeti boşalt',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () => _confirmClear(context, ref),
            ),
        ],
      ),
      body: lines.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => StatusView(
          icon: Icons.cloud_off_rounded,
          title: 'Fiyatlar güncellenemedi',
          message: 'Seçili müşterinin fiyatları alınamadı; sipariş eski '
              'fiyatla gönderilmesin diye beklemede.\n${apiErrorMessage(error)}',
          actionLabel: 'Tekrar dene',
          onAction: () => ref.read(cartProvider.notifier).refreshPrices(),
        ),
        data: (list) {
          if (list.isEmpty) return const _EmptyCart();
          return LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final lineList = ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 24, color: AppColors.line),
                itemBuilder: (context, index) => _CartLineTile(
                  cartLine: list[index],
                  compact: constraints.maxWidth < 560,
                ),
              );
              if (wide) {
                // Tablet yatay ve web: satirlar solda, ozet sagda sabit.
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: lineList),
                    const VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: AppColors.line,
                    ),
                    const SizedBox(
                      width: 360,
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(16),
                        child: _CartSummary(),
                      ),
                    ),
                  ],
                );
              }
              // Telefon: satirlar kayar, ozet altta sabit.
              return Column(
                children: [
                  Expanded(child: lineList),
                  DecoratedBox(
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(top: BorderSide(color: AppColors.line)),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: constraints.maxHeight * 0.6,
                          ),
                          child: const SingleChildScrollView(
                            child: _CartSummary(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sepeti boşalt'),
        content: const Text('Sepetteki tüm ürünler silinsin mi?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Boşalt'),
          ),
        ],
      ),
    );
    if (ok ?? false) ref.read(cartProvider.notifier).clear();
  }
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart();

  @override
  Widget build(BuildContext context) {
    return StatusView(
      icon: Icons.shopping_bag_outlined,
      title: 'Sepetiniz boş',
      message: 'Katalogdan ürün ekleyin; miktarı adet olarak girebilirsiniz.',
      actionLabel: 'Kataloğa git',
      onAction: () => context.go('/'),
    );
  }
}

class _CartLineTile extends ConsumerWidget {
  const _CartLineTile({required this.cartLine, required this.compact});

  final CartLine cartLine;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final line = cartLine.line;
    final cart = ref.read(cartProvider.notifier);

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(line.productName, style: theme.textTheme.titleSmall),
        const SizedBox(height: 2),
        Text(
          '${formatKurusExVat(line.unitPriceKurus)} / adet'
          '${line.unitsPerCase > 1 ? ' · koli içi ${line.unitsPerCase}' : ''}',
          style: theme.textTheme.bodySmall,
        ),
        if (cartLine.priceSource != PriceSource.general)
          Text(
            cartLine.priceSource.label,
            style: theme.textTheme.labelSmall?.copyWith(color: AppColors.clay),
          ),
      ],
    );
    final stepper = QuantityStepper(
      quantity: line.quantity,
      onChanged: (value) => cart.setQuantity(line.barcode, value),
    );
    final total = Text(
      formatKurus(line.netKurus),
      textAlign: TextAlign.end,
      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    );
    final remove = IconButton(
      tooltip: 'Sepetten çıkar',
      icon: const Icon(Icons.close),
      onPressed: () => cart.remove(line.barcode),
    );

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [Expanded(child: info), remove]),
          const SizedBox(height: 8),
          Row(children: [stepper, const Spacer(), total]),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: info),
        const SizedBox(width: 12),
        stepper,
        SizedBox(width: 130, child: total),
        remove,
      ],
    );
  }
}

class _CartSummary extends ConsumerStatefulWidget {
  const _CartSummary();

  @override
  ConsumerState<_CartSummary> createState() => _CartSummaryState();
}

class _CartSummaryState extends ConsumerState<_CartSummary> {
  late final _note = TextEditingController(text: ref.read(cartNoteProvider));

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    // Yanit gelene kadar bu ozet ekrandan kalkmis olabilir; ref kullanilmaz.
    final container = ProviderScope.containerOf(context, listen: false);
    final order =
        await ref.read(orderSubmitProvider.notifier).submit(note: _note.text);
    if (order == null && container.read(orderSubmitProvider.notifier).queued) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Bağlantı yok. Sipariş cihazda saklandı, bağlantı '
            'gelince gönderilecek.'),
      ));
      router.go('/orders/pending');
      return;
    }
    if (order == null) {
      final error = container.read(orderSubmitProvider).error;
      if (error == null) return;
      messenger.showSnackBar(
        SnackBar(content: Text(orderActionErrorMessage(error))),
      );
      return;
    }
    messenger.showSnackBar(
      SnackBar(content: Text('Sipariş ${order.displayNumber} gönderildi')),
    );
    router.go('/orders/${order.id}');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totals = ref.watch(cartTotalsProvider);
    final customer = ref.watch(selectedCustomerProvider);
    final submitting = ref.watch(orderSubmitProvider).isLoading;
    final dealer = ref.watch(currentUserProvider)?.role.isDealer ?? false;
    ref.listen(cartNoteProvider, (_, next) {
      if (_note.text != next) _note.text = next;
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _TotalRow(
          label: 'Ara toplam (KDV hariç)',
          value: formatKurus(totals.netKurus),
        ),
        _TotalRow(label: 'KDV', value: formatKurus(totals.vatKurus)),
        const Divider(),
        _TotalRow(
          label: 'Genel toplam',
          value: formatKurus(totals.grossKurus),
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        Text(
          '${totals.lineCount} ürün · ${totals.quantity} adet',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          onChanged: (text) => ref.read(cartNoteProvider.notifier).state = text,
          // Sunucudaki sinir; cevrimdisi siparis sonradan reddedilmesin.
          inputFormatters: [LengthLimitingTextInputFormatter(1000)],
          maxLines: 2,
          minLines: 1,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
            labelText: 'Sipariş notu (isteğe bağlı)',
          ),
        ),
        const SizedBox(height: 12),
        if (customer == null && dealer)
          const OwnCustomerStatus()
        else if (customer == null)
          OutlinedButton.icon(
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Sipariş için müşteri seçin'),
            onPressed: () => context.push('/customers'),
          )
        else
          FilledButton.icon(
            icon: submitting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
            label: Text(dealer
                ? 'Siparişi gönder'
                : '${customer.name} için siparişi gönder'),
            onPressed: submitting ? null : _submit,
          ),
      ],
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({required this.label, required this.value, this.style});

  final String label;
  final String value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}
