import '../domain/product.dart';

/// API'nin urun JSON'u. Alan adlari ASP.NET Core API'nin camelCase
/// ciktisina gore. API degisirse yalnizca bu dosya degisir.
/// API fiyati ondalikli TL olarak gonderir (89.9); domain'e kurus (8990)
/// olarak gecer.
class ProductDto {
  const ProductDto({
    required this.barcode,
    required this.name,
    required this.brand,
    required this.category,
    required this.price,
    required this.vatRate,
    this.unitsPerCase,
    this.imageUrl,
  });

  final String barcode;
  final String name;
  final String brand;
  final String category;
  final num price;
  final num vatRate;
  final int? unitsPerCase;
  final String? imageUrl;

  factory ProductDto.fromJson(Map<String, dynamic> json) => ProductDto(
        barcode: json['barcode'] as String,
        name: json['name'] as String,
        brand: json['brand'] as String? ?? '',
        category: json['category'] as String? ?? '',
        price: json['price'] as num,
        vatRate: json['vatRate'] as num,
        unitsPerCase: (json['unitsPerCase'] as num?)?.toInt(),
        imageUrl: json['imageUrl'] as String?,
      );

  Product toDomain() => Product(
        barcode: barcode,
        name: name,
        brand: brand,
        category: category,
        priceKurus: (price * 100).round(),
        vatRate: vatRate.toInt(),
        unitsPerCase: unitsPerCase,
        imageUrl: imageUrl,
      );
}
