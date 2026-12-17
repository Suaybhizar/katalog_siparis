import '../../../core/formatting/money_input.dart';
import '../../../core/formatting/money_parser.dart';
import '../domain/customer_price.dart';
import '../domain/price_list.dart';

/// API'nin fiyat listesi JSON'u (/price-lists). Tutarlar metin (D-030),
/// tarihler ISO 8601 (UTC). API degisirse yalnizca bu dosya degisir.
PriceList priceListFromJson(Map<String, dynamic> json) => PriceList(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      isDefault: json['isDefault'] as bool? ?? false,
      validFrom: _date(json['validFrom']),
      validTo: _date(json['validTo']),
      isCurrentlyValid: json['isCurrentlyValid'] as bool? ?? true,
      itemCount: (json['itemCount'] as num?)?.toInt() ?? 0,
      customerCount: (json['customerCount'] as num?)?.toInt() ?? 0,
      rowVersion: json['rowVersion'] as String,
    );

DateTime? _date(Object? value) =>
    value is String ? DateTime.parse(value).toUtc() : null;

/// POST govdesi (PriceListInput); PUT icin rowVersion eklenir.
Map<String, dynamic> priceListJson(PriceListDraft d, {String? rowVersion}) => {
      'name': d.name.trim(),
      'isDefault': d.isDefault,
      'validFrom': d.validFrom?.toUtc().toIso8601String(),
      'validTo': d.validTo?.toUtc().toIso8601String(),
      if (rowVersion != null) 'rowVersion': rowVersion,
    };

PriceListItem priceListItemFromJson(Map<String, dynamic> json) => PriceListItem(
      productId: (json['productId'] as num).toInt(),
      barcode: json['barcode'] as String,
      productName: json['productName'] as String,
      brandName: json['brandName'] as String? ?? '',
      basePriceKurus: parseMoneyToKurus(json['basePrice']),
      priceKurus: parseMoneyToKurus(json['price']),
    );

/// Fiyat govdesi: PUT /price-lists/{id}/items/{productId} ve
/// PUT /customers/{id}/prices/{productId}.
Map<String, dynamic> priceInputJson(int priceKurus) =>
    {'price': kurusToApi(priceKurus)};

/// GET /products ogesi (yonetici gorunumu: id ve basePrice dolu).
ProductOption productOptionFromJson(Map<String, dynamic> json) {
  final brand = json['brand'];
  return ProductOption(
    id: (json['id'] as num).toInt(),
    barcode: json['barcode'] as String,
    name: json['name'] as String,
    brandName: brand is Map<String, dynamic> ? brand['name'] as String : '',
    basePriceKurus: parseMoneyToKurus(json['basePrice'] ?? json['price']),
  );
}

PricingPage<T> pricingPageFromJson<T>(
  Map<String, dynamic> json,
  T Function(Map<String, dynamic>) fromJson, {
  required int pageSize,
}) =>
    PricingPage(
      items: (json['items'] as List<dynamic>? ?? const [])
          .map((e) => fromJson(e as Map<String, dynamic>))
          .toList(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['pageSize'] as num?)?.toInt() ?? pageSize,
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
    );

/// GET/PUT /customers/{id}/prices ogesi.
CustomerPrice customerPriceFromJson(Map<String, dynamic> json) => CustomerPrice(
      productId: (json['productId'] as num).toInt(),
      barcode: json['barcode'] as String,
      productName: json['productName'] as String,
      brandName: json['brandName'] as String? ?? '',
      priceKurus: parseMoneyToKurus(json['price']),
      fallbackKurus: parseMoneyToKurus(json['fallbackPrice']),
      fallbackSource: switch (json['fallbackSource']) {
        'CustomerList' => FallbackSource.customerList,
        'DefaultList' => FallbackSource.defaultList,
        _ => FallbackSource.base,
      },
    );
