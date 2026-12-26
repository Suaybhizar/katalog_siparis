import 'package:dio/dio.dart';

import '../../../core/formatting/money_parser.dart';
import '../../catalog/data/product_dto.dart' show priceSourceFromApi;
import '../domain/offline_customer.dart';

/// GET /offline/customer-prices?page&pageSize (yalnizca satis temsilcisi).
class ApiOfflineCustomerSource implements OfflineCustomerSource {
  ApiOfflineCustomerSource(this._dio);

  final Dio _dio;

  /// Sunucu siniri 20; musteri basina binlerce fiyat olabilir.
  static const pageSize = 10;

  @override
  Future<List<OfflineCustomer>> getAll() async {
    final result = <String, OfflineCustomer>{};
    for (var page = 1;; page++) {
      final response = await _dio.get<Map<String, dynamic>>(
        '/offline/customer-prices',
        queryParameters: {'page': page, 'pageSize': pageSize},
      );
      final json = response.data!;
      final items = json['items'] as List<dynamic>;
      for (final item in items) {
        final customer = offlineCustomerFromJson(item as Map<String, dynamic>);
        result[customer.id] = customer;
      }
      if (items.isEmpty ||
          page * pageSize >= (json['totalCount'] as num).toInt()) {
        return result.values.toList();
      }
    }
  }
}

OfflineCustomer offlineCustomerFromJson(Map<String, dynamic> json) =>
    OfflineCustomer(
      id: (json['id'] as num).toInt().toString(),
      code: json['code'] as String,
      name: json['title'] as String,
      city: json['city'] as String?,
      prices: [
        for (final p in (json['prices'] as List<dynamic>? ?? const []))
          OfflinePrice(
            barcode: (p as Map<String, dynamic>)['barcode'] as String,
            priceKurus: parseMoneyToKurus(p['price']),
            source: priceSourceFromApi(p['priceSource'] as String?),
          ),
      ],
    );
