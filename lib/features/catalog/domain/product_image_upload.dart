import 'dart:typed_data';

/// Yuklenebilen gorsel turleri. Tur, dosya adindan degil icerikten belirlenir:
/// kucultulen gorselin adi ile icerigi uyusmayabilir.
enum ProductImageType {
  jpeg('jpg', 'image/jpeg'),
  png('png', 'image/png'),
  webp('webp', 'image/webp');

  const ProductImageType(this.extension, this.mimeType);

  final String extension;
  final String mimeType;

  static ProductImageType? detect(Uint8List bytes) {
    bool has(List<int> signature, [int offset = 0]) {
      if (bytes.length < offset + signature.length) return false;
      for (var i = 0; i < signature.length; i++) {
        if (bytes[offset + i] != signature[i]) return false;
      }
      return true;
    }

    if (has(const [0xFF, 0xD8, 0xFF])) return jpeg;
    if (has(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) return png;
    // 'RIFF' + 4 bayt boyut + 'WEBP'
    if (has(const [0x52, 0x49, 0x46, 0x46]) &&
        has(const [0x57, 0x45, 0x42, 0x50], 8)) {
      return webp;
    }
    return null;
  }
}

abstract final class ProductImageUpload {
  static const maxBytes = 2 * 1024 * 1024;

  static const _unsupported =
      'Yalnızca JPG, PNG veya WebP görsel yüklenebilir.';

  /// Gecerliyse null; degilse sunucununkiyle ayni mesaj.
  static String? validate(Uint8List bytes) {
    if (bytes.isEmpty) return 'Görsel seçilmelidir.';
    if (bytes.length > maxBytes) return 'Görsel en fazla 2 MB olabilir.';
    if (ProductImageType.detect(bytes) == null) return _unsupported;
    return null;
  }
}
