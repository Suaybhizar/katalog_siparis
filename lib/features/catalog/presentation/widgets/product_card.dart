import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/formatting/price_format.dart';
import '../../../../core/text/turkish_text.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/product.dart';
import 'product_artwork.dart';

/// Katalog izgarasindaki urun karti.
///
/// Web ve masaustunde fare ustune gelince hafifce yukselir; dokunmatik
/// cihazlarda Material dalga efekti calisir.
class ProductCard extends StatefulWidget {
  const ProductCard({
    super.key,
    required this.product,
    this.action,
    this.price,
  });

  final Product product;

  /// Istege bagli fiyat gorunumu. Verilmezse genel liste fiyati yazilir.
  /// Siparis ozelligi burada secili musteriye ozel fiyati gosterir.
  final Widget? price;

  /// Fiyat satirinin sagindaki istege bagli eylem (ornek: sepete ekle).
  final Widget? action;

  @override
  State<ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<ProductCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final product = widget.product;
    final radius = BorderRadius.circular(AppRadius.md);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(0, _hovered ? -3 : 0, 0),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: radius,
        border: Border.all(
          color: _hovered
              ? AppColors.plum.withValues(alpha: 0.35)
              : AppColors.line,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.plum.withValues(alpha: _hovered ? 0.10 : 0.03),
            blurRadius: _hovered ? 24 : 8,
            offset: Offset(0, _hovered ? 10 : 2),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/product/${product.barcode}'),
          onHover: (value) => setState(() => _hovered = value),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: 'product-${product.barcode}',
                      child: ProductArtwork(product: product, thumbnail: true),
                    ),
                    if (product.unitsPerCase != null)
                      Positioned(
                        left: AppSpace.sm,
                        top: AppSpace.sm,
                        child: _CaseBadge(units: product.unitsPerCase!),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.md,
                    AppSpace.md,
                    AppSpace.md,
                    AppSpace.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        turkishToUpperCase(product.brand),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall,
                      ),
                      const SizedBox(height: AppSpace.xs),
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w500),
                      ),
                      const Spacer(),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: widget.price ??
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: formatKurus(product.priceKurus),
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: AppTheme.tabularFigures,
                                        ),
                                      ),
                                      TextSpan(
                                        text: ' + KDV',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                          ),
                          if (widget.action != null) widget.action!,
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CaseBadge extends StatelessWidget {
  const _CaseBadge({required this.units});

  final int units;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.sm,
        vertical: AppSpace.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.line),
      ),
      child: Text(
        'Koli içi $units',
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: AppColors.champagne,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
