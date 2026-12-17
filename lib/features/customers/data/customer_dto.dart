import '../domain/customer.dart';
import '../domain/customer_query.dart';

/// API'nin musteri listesi JSON'u (GET /customers). Alan adlari ASP.NET
/// Core'un camelCase ciktisina gore; API degisirse yalnizca bu dosya degisir.
Customer customerFromJson(Map<String, dynamic> json) => Customer(
      id: (json['id'] as num).toInt().toString(),
      code: json['code'] as String,
      name: json['title'] as String,
      city: json['city'] as String?,
      priceListId: (json['priceListId'] as num?)?.toInt(),
      priceListName: json['priceListName'] as String?,
      isActive: json['isActive'] as bool? ?? true,
    );

CustomerPage customerPageFromJson(Map<String, dynamic> json) => CustomerPage(
      items: (json['items'] as List<dynamic>? ?? const [])
          .map((e) => customerFromJson(e as Map<String, dynamic>))
          .toList(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize:
          (json['pageSize'] as num?)?.toInt() ?? CustomerQuery.defaultPageSize,
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
    );
