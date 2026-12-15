import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../catalog/domain/product.dart';
import '../../application/cart_controller.dart';
import 'case_quantity_stepper.dart';

/// Sepete ekleme.
///
/// - Tam boy (detay ekrani): sepette yoksa "Sepete ekle (1 koli)" dugmesi,
///   varsa koli adedi secici.
/// - Kompakt (katalog karti): tek simge; her dokunus 1 koli ekler,
///   rozet sepetteki koli sayisini gosterir. Kart dar oldugu icin adet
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
    final cases =
        ref.watch(cartProvider.select((cart) => cart[product.barcode] ?? 0));
    final cart = ref.read(cartProvider.notifier);
    final units = product.unitsPerCase ?? 1;

    if (compact) {
      return IconButton.filledTonal(
        tooltip: units > 1 ? '1 koli ekle ($units adet)' : '1 adet ekle',
        visualDensity: VisualDensity.compact,
        style: IconButton.styleFrom(
          backgroundColor: cases > 0 ? AppColors.plum : AppColors.plumSoft,
          foregroundColor: cases > 0 ? Colors.white : AppColors.plum,
        ),
        onPressed: () => cart.add(product.barcode),
        icon: Badge(
          isLabelVisible: cases > 0,
          label: Text('$cases'),
          backgroundColor: AppColors.clay,
          child: const Icon(Icons.add_shopping_cart_rounded, size: 20),
        ),
      );
    }

    if (cases == 0) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          icon: const Icon(Icons.add_shopping_cart_rounded),
          label: Text(units > 1 ? 'Sepete ekle (1 koli)' : 'Sepete ekle'),
          onPressed: () => cart.add(product.barcode),
        ),
      );
    }

    return CaseQuantityStepper(
      cases: cases,
      unitsPerCase: units,
      onChanged: (value) => cart.setCases(product.barcode, value),
    );
  }
}
