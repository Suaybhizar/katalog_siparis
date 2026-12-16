/// Marka ve kategori, filtre listeleri icin. Saf Dart.
library;

class Brand {
  const Brand({required this.id, required this.name});

  final int id;
  final String name;
}

class Category {
  const Category({
    required this.id,
    required this.name,
    this.parentId,
    this.sortOrder = 0,
  });

  final int id;
  final String name;

  /// Alt kategori ise ust kategorinin id'si.
  final int? parentId;
  final int sortOrder;
}
