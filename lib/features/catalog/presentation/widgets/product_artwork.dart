import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/product_image.dart';
import '../../domain/product.dart';
import 'category_style.dart';

/// Urun gorseli; gorsel yoksa kategori renginde bir "ambalaj" yer tutucusu.
///
/// Ortak ProductImage (core/widgets) yalnizca ag gorselini yukler.
/// Katalog bu bilesenle kategoriye ozel bir gorunum ekler.
class ProductArtwork extends StatelessWidget {
  const ProductArtwork({
    super.key,
    required this.product,
    this.iconSize = 40,
    this.thumbnail = false,
  });

  final Product product;
  final double iconSize;

  /// true: kucuk kopya varsa o indirilir (listeler).
  final bool thumbnail;

  @override
  Widget build(BuildContext context) {
    final placeholder = _CategoryPlaceholder(
      style: CategoryStyle.of(product.category),
      iconSize: iconSize,
    );
    final url =
        thumbnail ? product.thumbnailUrl ?? product.imageUrl : product.imageUrl;
    if (url == null) return placeholder;
    return Stack(
      fit: StackFit.expand,
      children: [
        placeholder,
        ProductImage(imageUrl: url),
      ],
    );
  }
}

class _CategoryPlaceholder extends StatelessWidget {
  const _CategoryPlaceholder({required this.style, required this.iconSize});

  final CategoryStyle style;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            style.background,
            Color.lerp(style.background, style.foreground, 0.12)!,
          ],
        ),
      ),
      child: Center(
        child: Container(
          width: iconSize * 2.2,
          height: iconSize * 2.2,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.55),
            border: Border.all(
              color: style.foreground.withValues(alpha: 0.15),
            ),
          ),
          child: Icon(style.icon, size: iconSize, color: style.foreground),
        ),
      ),
    );
  }
}
