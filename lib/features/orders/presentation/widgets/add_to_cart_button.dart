import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatting/count_format.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../catalog/domain/product.dart';
import '../../application/cart_controller.dart';
import 'quantity_stepper.dart';

/// Sepete ekleme.
///
/// - Tam boy (detay ekrani): sepette yoksa "Sepete ekle" dugmesi (1 adet),
///   varsa adet secici.
/// - Kompakt (katalog karti): tek simge; her dokunus 1 adet ekler,
///   rozet sepetteki adedi gosterir. Kart dar oldugu icin adet
///   secici burada yer almaz; adet detayda veya sepette degistirilir.
class AddToCartButton extends ConsumerWidget {
  const AddToCartButton({
    super.key,
    required this.product,
    this.compact = false,
  });

  final Product product;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quantity = ref
        .watch(cartProvider.select((cart) => cart.quantityOf(product.barcode)));
    final cart = ref.read(cartProvider.notifier);

    if (compact) {
      return IconButton.filledTonal(
        tooltip: '1 adet ekle',
        visualDensity: VisualDensity.compact,
        style: IconButton.styleFrom(
          backgroundColor: quantity > 0 ? AppColors.plum : AppColors.plumSoft,
          foregroundColor: quantity > 0 ? Colors.white : AppColors.plum,
        ),
        onPressed: () => cart.add(product),
        icon: Badge(
          isLabelVisible: quantity > 0,
          label: Text(formatBadgeCount(quantity)),
          backgroundColor: AppColors.clay,
          child: const Icon(Icons.add_shopping_cart_rounded, size: 20),
        ),
      );
    }

    if (quantity == 0) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          icon: const Icon(Icons.add_shopping_cart_rounded),
          label: const Text('Sepete ekle'),
          onPressed: () => cart.add(product),
        ),
      );
    }

    return QuantityStepper(
      quantity: quantity,
      onChanged: (value) => cart.setQuantity(product.barcode, value),
    );
  }
}
