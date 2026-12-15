import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

/// Urun gorseli. Adres yoksa ya da yuklenemezse yer tutucu gosterir.
/// Katalog, urun detayi ve (ileride) sepet/siparis ekranlarinda ortak.
class ProductImage extends StatelessWidget {
  const ProductImage({super.key, this.imageUrl, this.iconSize = 40});

  final String? imageUrl;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(child: Icon(Icons.spa_outlined, size: iconSize)),
    );
    final url = imageUrl;
    if (url == null || url.isEmpty) return placeholder;
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      placeholder: (_, __) => placeholder,
      errorWidget: (_, __, ___) => placeholder,
    );
  }
}
