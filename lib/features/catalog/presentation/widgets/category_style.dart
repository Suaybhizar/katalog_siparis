import 'package:material_ui/material_ui.dart';

/// Her kategoriye yumusak bir zemin rengi, koyu bir vurgu rengi ve ikon.
///
/// Urun gorseli olmadiginda bile kartlar birbirinden ayrisir ve
/// kullanici kategoriyi renginden tanir. Bilinmeyen (yeni) kategoriler
/// adlarindan turetilen sabit bir renk alir; boylece API'den gelen yeni
/// bir kategori icin kod degisikligi gerekmez.
@immutable
class CategoryStyle {
  const CategoryStyle({
    required this.background,
    required this.foreground,
    required this.icon,
  });

  final Color background;
  final Color foreground;
  final IconData icon;

  static const List<(Color, Color)> _palette = [
    (Color(0xFFF4E4DE), Color(0xFF9A4B3A)), // seftali
    (Color(0xFFE3EBE3), Color(0xFF4E6B57)), // ada cayi
    (Color(0xFFF2E1EA), Color(0xFF9B3F63)), // gul
    (Color(0xFFE6E4F0), Color(0xFF55507F)), // lavanta
    (Color(0xFFF3EBDA), Color(0xFF8A6A33)), // sampanya
    (Color(0xFFE0ECEE), Color(0xFF3F6870)), // deniz
  ];

  static const Map<String, int> _knownColors = {
    'Cilt Bakımı': 0,
    'Saç Bakımı': 1,
    'Makyaj': 2,
    'Kişisel Bakım': 3,
  };

  static const Map<String, IconData> _knownIcons = {
    'Cilt Bakımı': Icons.spa_outlined,
    'Saç Bakımı': Icons.water_drop_outlined,
    'Makyaj': Icons.brush_outlined,
    'Kişisel Bakım': Icons.clean_hands_outlined,
  };

  factory CategoryStyle.of(String category) {
    final index = _knownColors[category] ??
        category.codeUnits.fold<int>(0, (sum, c) => sum + c) % _palette.length;
    final (background, foreground) = _palette[index];
    return CategoryStyle(
      background: background,
      foreground: foreground,
      icon: _knownIcons[category] ?? Icons.inventory_2_outlined,
    );
  }
}
