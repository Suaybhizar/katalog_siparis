import 'dart:typed_data';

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
    // CachedNetworkImage data: adresini acamaz (sahte depodaki yuklemeler).
    if (url.startsWith('data:')) {
      return _DataImage(url: url, placeholder: placeholder);
    }
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      placeholder: (_, __) => placeholder,
      errorWidget: (_, __, ___) => placeholder,
    );
  }
}

class _DataImage extends StatefulWidget {
  const _DataImage({required this.url, required this.placeholder});

  final String url;
  final Widget placeholder;

  @override
  State<_DataImage> createState() => _DataImageState();
}

class _DataImageState extends State<_DataImage> {
  /// Her build'de yeniden cozulurse Image yeni gorsel sanip titrer.
  late Uint8List? _bytes = _decode(widget.url);

  @override
  void didUpdateWidget(_DataImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _bytes = _decode(widget.url);
  }

  static Uint8List? _decode(String url) {
    try {
      return UriData.parse(url).contentAsBytes();
    } on FormatException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes == null || bytes.isEmpty) return widget.placeholder;
    return Image.memory(
      bytes,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => widget.placeholder,
    );
  }
}
