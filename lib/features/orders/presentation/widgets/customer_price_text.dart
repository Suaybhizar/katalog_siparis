import 'package:material_ui/material_ui.dart';

import '../../../../core/formatting/price_format.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../catalog/domain/product.dart';
import '../../../catalog/domain/price_source.dart';

/// Katalog kartindaki fiyat: sunucu secili musteriye gore cozer (D-032).
/// Ozel veya liste fiyatiysa vurgu rengiyle yazilir; ustune gelince
/// (veya uzun basinca) fiyatin kaynagi ve genel fiyat gorunur. Bayiye genel
/// fiyat gelmez; o zaman yalnizca kaynak yazar.
/// Kart yuksekligi sabit oldugu icin tek satira sigar.
class CustomerPriceText extends StatelessWidget {
  const CustomerPriceText({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final custom = product.priceSource != PriceSource.general;

    final text = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: formatKurus(product.priceKurus),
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
      message: switch (product.basePriceKurus) {
        final base? =>
          '${product.priceSource.label} · genel: ${formatKurus(base)}',
        null => product.priceSource.label,
      },
      child: text,
    );
  }
}
