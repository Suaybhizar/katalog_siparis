import '../domain/customer.dart';
import '../domain/customer_detail.dart';
import '../domain/customer_query.dart';
import '../domain/deleted_customer.dart';

/// API'nin musteri JSON'u (GET/POST/PUT /customers). Alan adlari ASP.NET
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

CustomerDetail customerDetailFromJson(Map<String, dynamic> json) =>
    CustomerDetail(
      id: (json['id'] as num).toInt().toString(),
      code: json['code'] as String,
      name: json['title'] as String,
      taxNumber: json['taxNumber'] as String?,
      taxOffice: json['taxOffice'] as String?,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      address: json['address'] as String?,
      city: json['city'] as String?,
      priceListId: (json['priceListId'] as num?)?.toInt(),
      priceListName: json['priceListName'] as String?,
      salesRepUserId: (json['salesRepUserId'] as num?)?.toInt(),
      salesRepName: json['salesRepName'] as String?,
      isActive: json['isActive'] as bool? ?? true,
      // byte[] JSON'da base64 metin olarak gelir.
      rowVersion: json['rowVersion'] as String,
    );

DeletedCustomer deletedCustomerFromJson(Map<String, dynamic> json) =>
    DeletedCustomer(
      id: (json['id'] as num).toInt().toString(),
      code: json['code'] as String,
      name: json['title'] as String,
      city: json['city'] as String?,
      deletedAt: DateTime.tryParse(json['deletedAt'] as String? ?? ''),
      anonymizedAt: DateTime.tryParse(json['anonymizedAt'] as String? ?? ''),
      rowVersion: json['rowVersion'] as String,
    );

/// Bos metin null gider (sunucu da bos alani null sayar).
String? _clean(String? value) {
  final v = value?.trim();
  return v == null || v.isEmpty ? null : v;
}

Map<String, dynamic> _profileJson(CustomerDraft d) => {
      'title': d.name.trim(),
      'taxNumber': _clean(d.taxNumber),
      'taxOffice': _clean(d.taxOffice),
      'phone': _clean(d.phone),
      'email': _clean(d.email),
      'address': _clean(d.address),
      'city': _clean(d.city),
      'priceListId': d.priceListId,
      'salesRepUserId': d.salesRepUserId,
      'isActive': d.isActive,
    };

/// POST /customers govdesi (CustomerInput).
Map<String, dynamic> createCustomerJson(CustomerDraft d) =>
    {'code': d.code.trim(), ..._profileJson(d)};

/// PUT /customers/{id} govdesi (UpdateCustomerInput). Kod gonderilmez.
Map<String, dynamic> updateCustomerJson(CustomerDraft d, String rowVersion) =>
    {..._profileJson(d), 'rowVersion': rowVersion};

/// GET /price-lists ogesi.
LookupOption priceListOptionFromJson(Map<String, dynamic> json) => LookupOption(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      note: json['isDefault'] == true
          ? 'Varsayılan'
          : json['isCurrentlyValid'] == false
              ? 'Şu an geçerli değil'
              : null,
    );

/// GET /users ogesi.
LookupOption userOptionFromJson(Map<String, dynamic> json) => LookupOption(
      id: (json['id'] as num).toInt(),
      name: json['fullName'] as String,
    );
