import 'package:dio/dio.dart';

import '../domain/customer.dart';
import '../domain/customer_pricing.dart';
import '../domain/customer_repository.dart';

/// API hazir oldugunda customerRepositoryProvider bu sinifa cevrilecek.
/// JSON donusumu data katmaninda kalir; domain modelleri API bicimini bilmez.
class ApiCustomerRepository implements CustomerRepository {
  ApiCustomerRepository(this._dio);

  final Dio _dio;

  @override
  Future<List<Customer>> getCustomers() async {
    final response = await _dio.get<List<dynamic>>('/customers');
    return (response.data ?? [])
        .cast<Map<String, dynamic>>()
        .map(_customerFromJson)
        .toList();
  }

  @override
  Future<CustomerPricing> getPricing(String customerId) async {
    final response =
        await _dio.get<Map<String, dynamic>>('/customers/$customerId/prices');
    final json = response.data ?? const {};
    return CustomerPricing(
      specialPrices: _pricesFromJson(json['specialPrices']),
      priceListPrices: _pricesFromJson(json['priceListPrices']),
    );
  }

  static Customer _customerFromJson(Map<String, dynamic> json) => Customer(
        id: json['id'].toString(),
        name: json['name'] as String,
        city: json['city'] as String? ?? '',
        taxNumber: json['taxNumber'] as String?,
        priceListName: json['priceListName'] as String?,
      );

  /// API fiyatlari ondalikli TL gonderir ({"8690...": 82.9}); kuruşa cevrilir.
  static Map<String, int> _pricesFromJson(Object? json) {
    if (json is! Map) return const {};
    return {
      for (final entry in json.entries)
        entry.key as String: ((entry.value as num) * 100).round(),
    };
  }
}
