import '../../../core/formatting/money_parser.dart';
import '../domain/catalog_filters.dart';
import '../domain/price_source.dart';
import '../domain/product.dart';
import '../domain/product_query.dart';

/// API'nin urun JSON'u (GET /products, /products/{barcode}). Alan adlari
/// ASP.NET Core'un camelCase ciktisina gore; API degisirse yalnizca bu dosya
/// degisir. Tutarlar metin gelir ("89.90", D-030) ve double'a cevrilmeden
/// kurusa gecer.
class ProductDto {
  const ProductDto._(this._json);

  final Map<String, dynamic> _json;

  factory ProductDto.fromJson(Map<String, dynamic> json) => ProductDto._(json);

  Product toDomain() {
    final brand = _json['brand'] as Map<String, dynamic>;
    final category = _json['category'] as Map<String, dynamic>;
    final basePrice = _json['basePrice'];
    return Product(
      barcode: _json['barcode'] as String,
      name: _json['name'] as String,
      brandId: (brand['id'] as num).toInt(),
      brand: brand['name'] as String,
      categoryId: (category['id'] as num).toInt(),
      category: category['name'] as String,
      priceKurus: parseMoneyToKurus(_json['price']),
      priceSource: priceSourceFromApi(_json['priceSource'] as String?),
      basePriceKurus: basePrice == null ? null : parseMoneyToKurus(basePrice),
      // KDV orani sunucuda decimal(5,2); Turkiye oranlari tam sayi (1, 10, 20).
      vatRate: (_json['vatRate'] as num).round(),
      unitsPerCase: (_json['packSize'] as num?)?.toInt(),
      imageUrl: _json['imageUrl'] as String?,
      thumbnailUrl: _json['thumbnailUrl'] as String?,
    );
  }
}

/// Sunucudaki kaynak adlari: Special, CustomerList, DefaultList, Base.
PriceSource priceSourceFromApi(String? value) => switch (value) {
      'Special' => PriceSource.special,
      'CustomerList' => PriceSource.priceList,
      _ => PriceSource.general,
    };

ProductPage productPageFromJson(Map<String, dynamic> json) => ProductPage(
      items: (json['items'] as List<dynamic>)
          .map((e) => ProductDto.fromJson(e as Map<String, dynamic>).toDomain())
          .toList(),
      page: (json['page'] as num).toInt(),
      pageSize: (json['pageSize'] as num).toInt(),
      totalCount: (json['totalCount'] as num).toInt(),
    );

Brand brandFromJson(Map<String, dynamic> json) => Brand(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      rowVersion: json['rowVersion'] as String? ?? '',
    );

Category categoryFromJson(Map<String, dynamic> json) => Category(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      parentId: (json['parentId'] as num?)?.toInt(),
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
      rowVersion: json['rowVersion'] as String? ?? '',
    );
