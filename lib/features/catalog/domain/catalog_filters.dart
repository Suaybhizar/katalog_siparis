/// Marka ve kategori: filtre listeleri ve yonetim icin. Saf Dart.
library;

class Brand {
  const Brand({required this.id, required this.name, this.rowVersion = ''});

  final int id;
  final String name;

  /// Okunan surum; guncellemede geri gonderilir (eszamanlilik).
  final String rowVersion;
}

class Category {
  const Category({
    required this.id,
    required this.name,
    this.parentId,
    this.sortOrder = 0,
    this.rowVersion = '',
  });

  final int id;
  final String name;

  /// Alt kategori ise ust kategorinin id'si.
  final int? parentId;
  final int sortOrder;
  final String rowVersion;
}

/// Kategori ve tum alt kategorilerinin kimlikleri; kategori yoksa bos.
Set<int> categoryWithDescendants(Iterable<Category> categories, int id) {
  if (!categories.any((c) => c.id == id)) return {};
  final result = <int>{};
  final pending = [id];
  while (pending.isNotEmpty) {
    final current = pending.removeLast();
    if (!result.add(current)) continue;
    pending.addAll(
        categories.where((c) => c.parentId == current).map((c) => c.id));
  }
  return result;
}

/// Formdan gelen kategori.
class CategoryDraft {
  const CategoryDraft({required this.name, this.parentId, this.sortOrder = 0});

  final String name;
  final int? parentId;
  final int sortOrder;
}

/// Form dogrulamasi: sunucudaki kurallarla ayni.
abstract final class CatalogNameRules {
  static const maxLength = 100;
  static const maxSortOrder = 10000;

  /// Sunucunun ad cakismasi mesajlari (409; eski surumden ayirmak icin).
  static const duplicateBrandMessage = 'Bu adla bir marka zaten var.';
  static const duplicateCategoryMessage =
      'Bu üst kategori altında bu adla bir kategori zaten var.';

  static String? brandName(String? value) => _name(value, 'Marka');

  static String? categoryName(String? value) =>
      _name(value, 'Kategori') ??
      // '>' Excel'de "Üst > Alt" yaziminin ayracidir.
      (value!.contains('>')
          ? "Kategori adında '>' karakteri kullanılamaz."
          : null);

  static String? sortOrder(String? value) {
    final v = int.tryParse(value?.trim() ?? '');
    return v == null || v < 0 || v > maxSortOrder
        ? 'Sıra numarası 0 ile $maxSortOrder arasında olmalıdır.'
        : null;
  }

  static String? _name(String? value, String label) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return '$label adı zorunludur.';
    if (v.length > maxLength) {
      return '$label adı en fazla $maxLength karakter olabilir.';
    }
    return null;
  }
}
