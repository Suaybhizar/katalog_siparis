import '../../../core/barcode/ean13.dart';

/// Yonetim ekraninin urunu (pasifler dahil). Fiyat, KDV haric genel fiyattir.
class AdminProduct {
  const AdminProduct({
    required this.id,
    required this.barcode,
    required this.name,
    required this.brandId,
    required this.brand,
    required this.categoryId,
    required this.category,
    required this.unit,
    required this.packSize,
    required this.vatRate,
    required this.basePriceKurus,
    required this.isActive,
    required this.rowVersion,
    this.imageUrl,
    this.thumbnailUrl,
  });

  final int id;
  final String barcode;
  final String name;
  final int brandId;
  final String brand;
  final int categoryId;
  final String category;
  final String unit;
  final int packSize;
  final int vatRate;
  final int basePriceKurus;
  final bool isActive;

  /// Okunan surum; guncellemede geri gonderilir (eszamanlilik).
  final String rowVersion;
  final String? imageUrl;

  /// Kucuk gorsel; yoksa [imageUrl] kullanilir.
  final String? thumbnailUrl;

  ProductDraft toDraft() => ProductDraft(
        barcode: barcode,
        name: name,
        brandId: brandId,
        categoryId: categoryId,
        unit: unit,
        packSize: packSize,
        vatRate: vatRate,
        basePriceKurus: basePriceKurus,
        isActive: isActive,
      );
}

/// Formdan gelen urun. Kayitli urunde barkod degismez, sunucuya gonderilmez.
class ProductDraft {
  const ProductDraft({
    required this.barcode,
    required this.name,
    required this.brandId,
    required this.categoryId,
    required this.unit,
    required this.packSize,
    required this.vatRate,
    required this.basePriceKurus,
    this.isActive = true,
  });

  final String barcode;
  final String name;
  final int brandId;
  final int categoryId;
  final String unit;
  final int packSize;
  final int vatRate;
  final int basePriceKurus;
  final bool isActive;

  /// Duzenlenebilen alanlar ayni mi (barkod haric)?
  bool sameFieldsAs(ProductDraft other) =>
      name == other.name &&
      brandId == other.brandId &&
      categoryId == other.categoryId &&
      unit == other.unit &&
      packSize == other.packSize &&
      vatRate == other.vatRate &&
      basePriceKurus == other.basePriceKurus &&
      isActive == other.isActive;
}

/// GET /admin/products sorgusu. [isActive] null ise aktif ve pasif birlikte.
class AdminProductQuery {
  const AdminProductQuery({
    this.search = '',
    this.brandId,
    this.categoryId,
    this.isActive,
    this.page = 1,
    this.pageSize = defaultPageSize,
  });

  static const defaultPageSize = 30;

  final String search;
  final int? brandId;
  final int? categoryId;
  final bool? isActive;
  final int page;
  final int pageSize;
}

/// Form dogrulamasi: sunucudaki kurallarla ayni.
abstract final class ProductRules {
  static const maxPackSize = 1000000;
  static const defaultUnit = 'Adet';
  static const defaultVatRate = 20;

  static final _digits = RegExp(r'^[0-9]+$');

  static String? barcode(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Barkod zorunludur.';
    if (v.length > 32) return 'Barkod en fazla 32 karakter olabilir.';
    if (!_digits.hasMatch(v)) {
      return 'Barkod yalnızca rakamlardan oluşmalıdır.';
    }
    // 13 hane EAN-13 sayilir (D-023); diger uzunluklar oldugu gibi kabul.
    if (v.length == 13 && !isValidEan13(v)) {
      return 'Barkodun kontrol hanesi hatalı; barkodu kontrol edin.';
    }
    return null;
  }

  static String? name(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Ürün adı zorunludur.';
    if (v.length > 200) return 'Ürün adı en fazla 200 karakter olabilir.';
    return null;
  }

  static String? unit(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Birim zorunludur.';
    if (v.length > 20) return 'Birim en fazla 20 karakter olabilir.';
    return null;
  }

  static String? packSize(String? value) {
    final v = int.tryParse(value?.trim() ?? '');
    if (v == null) return 'Koli içi adet tam sayı olmalıdır.';
    if (v < 1) return 'Koli içi adet en az 1 olmalıdır.';
    if (v > maxPackSize) return 'Koli içi adet çok büyük.';
    return null;
  }

  static String? vatRate(String? value) {
    final v = int.tryParse(value?.trim() ?? '');
    if (v == null) return 'KDV oranı tam sayı olmalıdır.';
    if (v < 0 || v > 100) return 'KDV oranı 0 ile 100 arasında olmalıdır.';
    return null;
  }
}
