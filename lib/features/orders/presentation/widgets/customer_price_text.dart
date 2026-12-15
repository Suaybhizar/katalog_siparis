import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatting/price_format.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../catalog/domain/product.dart';
import '../../../customers/domain/customer_pricing.dart';
import '../../application/cart_controller.dart';

/// Katalog kartindaki fiyat: secili musteriye gore hesaplanir.
/// Ozel veya liste fiyatiysa vurgu rengiyle yazilir; ustune gelince
/// (veya uzun basinca) fiyatin kaynagi ve genel fiyat gorunur.
/// Kart yuksekligi sabit oldugu icin tek satira sigar.
class CustomerPriceText extends ConsumerWidget {
  const CustomerPriceText({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final price = ref.watch(productPriceProvider(product));
    final custom = price.source != PriceSource.general;

    final text = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: formatKurus(price.unitPriceKurus),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: AppTheme.tabularFigures,
              color: custom ? AppColors.clay : null,
            ),
          ),
          TextSpan(text: ' + KDV', style: theme.textTheme.bodySmall),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    if (!custom) return text;
    return Tooltip(
      message: '${price.source.label} · genel: '
          '${formatKurus(product.priceKurus)}',
      child: text,
    );
  }
}
