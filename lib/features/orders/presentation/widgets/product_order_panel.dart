import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/formatting/price_format.dart';
import '../../../../core/text/turkish_text.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../catalog/domain/product.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../customers/application/customer_providers.dart';
import '../../../customers/presentation/widgets/own_customer_status.dart';
import '../../../catalog/domain/price_source.dart';
import '../../application/cart_controller.dart';
import 'add_to_cart_button.dart';

/// Urun detayinda fiyat kartinin altindaki siparis bolumu:
/// secili musterinin fiyati, koli fiyati (bilgi) ve adet secimi.
class ProductOrderPanel extends ConsumerWidget {
  const ProductOrderPanel({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final customer = ref.watch(selectedCustomerProvider);
    final inCart = ref.watch(
        cartProvider.select((c) => c.items.containsKey(product.barcode)));
    final units = product.unitsPerCase ?? 1;
    final dealer = ref.watch(currentUserProvider)?.role.isDealer ?? false;

    return Container(
      padding: const EdgeInsets.all(AppSpace.xl),
      decoration: BoxDecoration(
        color: AppColors.plumSoft,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (customer == null && dealer)
            const OwnCustomerStatus()
          else if (customer == null)
            Row(
              children: [
                const Icon(Icons.storefront_outlined, color: AppColors.plum),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Text(
                    'Müşteriye özel fiyat için müşteri seçin.',
                    style: textTheme.bodyMedium,
                  ),
                ),
                TextButton(
                  onPressed: () => context.push('/customers'),
                  child: const Text('Müşteri seç'),
                ),
              ],
            )
          else ...[
            Text(
              turkishToUpperCase(customer.name),
              style: textTheme.labelSmall?.copyWith(color: AppColors.plum),
            ),
            const SizedBox(height: AppSpace.sm),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.sm,
              runSpacing: AppSpace.xs,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: formatKurus(product.priceKurus),
                        style: textTheme.headlineSmall?.copyWith(
                          fontFamily: AppTheme.sans,
                          fontWeight: FontWeight.w700,
                          fontFeatures: AppTheme.tabularFigures,
                          color: AppColors.plum,
                        ),
                      ),
                      TextSpan(text: ' + KDV', style: textTheme.bodyMedium),
                    ],
                  ),
                ),
                _SourceChip(source: product.priceSource),
              ],
            ),
            if (units > 1)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xs),
                child: Text(
                  'Koli fiyatı ($units adet): '
                  '${formatKurus(product.priceKurus * units)} + KDV',
                  style:
                      textTheme.bodyMedium?.copyWith(color: AppColors.inkMuted),
                ),
              ),
          ],
          const SizedBox(height: AppSpace.lg),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AddToCartButton(product: product),
                ),
              ),
              if (inCart)
                TextButton.icon(
                  icon: const Icon(Icons.shopping_cart_outlined),
                  label: const Text('Sepete git'),
                  onPressed: () => context.go('/cart'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SourceChip extends StatelessWidget {
  const _SourceChip({required this.source});

  final PriceSource source;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (source) {
      PriceSource.special => (AppColors.clay, Colors.white),
      PriceSource.priceList => (AppColors.champagneSoft, AppColors.champagne),
      PriceSource.general => (AppColors.surface, AppColors.inkMuted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        source.label,
        style: Theme.of(context)
            .textTheme
            .labelMedium
            ?.copyWith(color: fg, fontWeight: FontWeight.w600),
      ),
    );
  }
}
