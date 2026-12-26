import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../catalog/domain/product.dart';
import '../../../customers/application/customer_providers.dart';
import '../../application/cart_controller.dart';
import 'quantity_stepper.dart';

/// Barkod ekraninda okunan urunu sepete ekleme. Secilen adet, sepetteki
/// adedin ustune eklenir; dugmeye basilana kadar sepet degismez.
class ScanAddPanel extends ConsumerStatefulWidget {
  const ScanAddPanel({super.key, required this.product, required this.onDone});

  final Product product;
  final VoidCallback onDone;

  @override
  ConsumerState<ScanAddPanel> createState() => _ScanAddPanelState();
}

class _ScanAddPanelState extends ConsumerState<ScanAddPanel> {
  int _quantity = 1;

  void _add() {
    ref.read(cartProvider.notifier).add(widget.product, quantity: _quantity);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${widget.product.name}: $_quantity adet eklendi'),
          duration: const Duration(seconds: 2),
        ),
      );
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final inCart = ref.watch(
        cartProvider.select((c) => c.quantityOf(widget.product.barcode)));
    final customer = ref.watch(selectedCustomerProvider);
    final muted = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: AppColors.inkMuted);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          customer == null
              ? 'Müşteri seçilmedi, genel fiyat gösteriliyor.'
              : '${customer.name} fiyatı',
          style: muted,
        ),
        if (inCart > 0) Text('Sepette $inCart adet var.', style: muted),
        const SizedBox(height: AppSpace.md),
        Center(
          child: QuantityStepper(
            quantity: _quantity,
            liveInput: true,
            onChanged: (value) => setState(
                () => _quantity = value.clamp(0, CartController.maxQuantity)),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        FilledButton.icon(
          icon: const Icon(Icons.add_shopping_cart_rounded),
          label: const Text('Sepete ekle'),
          onPressed: _quantity > 0 ? _add : null,
        ),
      ],
    );
  }
}
