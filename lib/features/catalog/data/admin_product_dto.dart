import '../../../core/formatting/money_input.dart';
import '../../../core/formatting/money_parser.dart';
import '../domain/admin_product.dart';

/// /admin/products ogesi. Fiyat metin gelir ve gider (D-030).
AdminProduct adminProductFromJson(Map<String, dynamic> json) {
  final brand = json['brand'] as Map<String, dynamic>;
  final category = json['category'] as Map<String, dynamic>;
  return AdminProduct(
    id: (json['id'] as num).toInt(),
    barcode: json['barcode'] as String,
    name: json['name'] as String,
    brandId: (brand['id'] as num).toInt(),
    brand: brand['name'] as String,
    categoryId: (category['id'] as num).toInt(),
    category: category['name'] as String,
    unit: json['unit'] as String,
    packSize: (json['packSize'] as num).toInt(),
    vatRate: (json['vatRate'] as num).round(),
    basePriceKurus: parseMoneyToKurus(json['basePrice']),
    isActive: json['isActive'] as bool,
    rowVersion: json['rowVersion'] as String,
    imageUrl: json['imageUrl'] as String?,
    thumbnailUrl: json['thumbnailUrl'] as String?,
  );
}

/// [rowVersion] yoksa ekleme (barkodlu), varsa guncelleme (barkodsuz) govdesi.
Map<String, dynamic> productDraftToJson(ProductDraft d, {String? rowVersion}) =>
    {
      if (rowVersion == null) 'barcode': d.barcode.trim(),
      'name': d.name.trim(),
      'brandId': d.brandId,
      'categoryId': d.categoryId,
      'unit': d.unit.trim(),
      'packSize': d.packSize,
      'vatRate': d.vatRate,
      'basePrice': kurusToApi(d.basePriceKurus),
      'isActive': d.isActive,
      if (rowVersion != null) 'rowVersion': rowVersion,
    };
