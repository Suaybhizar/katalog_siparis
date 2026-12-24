import 'package:dio/dio.dart';

import '../../../core/paging/paged_result.dart';
import '../../../core/paging/paged_result_dto.dart';
import '../domain/customer_price.dart';
import '../domain/price_list.dart';
import '../domain/pricing_repository.dart';
import 'price_list_dto.dart';

/// ASP.NET Core API ile calisir (USE_FAKE_API=false).
///   GET/POST /price-lists, GET/PUT/DELETE /price-lists/{id}
///   GET /price-lists/{id}/items?q, PUT/DELETE /price-lists/{id}/items/{productId}
///   GET /customers/{id}/prices?q, PUT/DELETE /customers/{id}/prices/{productId}
///   GET /products?search (urun secici)
class ApiPricingRepository implements PricingRepository {
  ApiPricingRepository(this._dio);

  final Dio _dio;

  static const _maxPageSize = 100;
  static const _productResultLimit = 20;

  @override
  Future<List<PriceList>> getPriceLists() async {
    final result = <PriceList>[];
    for (var page = 1;; page++) {
      final response = await _dio.get<Map<String, dynamic>>(
        '/price-lists',
        queryParameters: {'page': page, 'pageSize': _maxPageSize},
      );
      final data = pagedResultFromJson(
        response.data ?? const {},
        priceListFromJson,
        pageSize: _maxPageSize,
      );
      result.addAll(data.items);
      if (data.items.isEmpty || !data.hasMore) return result;
    }
  }

  @override
  Future<PriceList> getPriceList(int id) async {
    final response = await _dio.get<Map<String, dynamic>>('/price-lists/$id');
    return priceListFromJson(response.data!);
  }

  @override
  Future<PriceList> createPriceList(PriceListDraft draft) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/price-lists',
      data: priceListJson(draft),
    );
    return priceListFromJson(response.data!);
  }

  @override
  Future<PriceList> updatePriceList(
    int id,
    PriceListDraft draft, {
    required String rowVersion,
  }) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/price-lists/$id',
      data: priceListJson(draft, rowVersion: rowVersion),
    );
    return priceListFromJson(response.data!);
  }

  @override
  Future<void> deletePriceList(int id) => _dio.delete<void>('/price-lists/$id');

  @override
  Future<PagedResult<PriceListItem>> getItems(
    int listId, {
    String search = '',
    int page = 1,
    int pageSize = 30,
  }) async {
    final term = search.trim();
    final response = await _dio.get<Map<String, dynamic>>(
      '/price-lists/$listId/items',
      queryParameters: {
        'page': page,
        'pageSize': pageSize,
        if (term.isNotEmpty) 'q': term,
      },
    );
    return pagedResultFromJson(
      response.data ?? const {},
      priceListItemFromJson,
      pageSize: pageSize,
    );
  }

  @override
  Future<PriceListItem> upsertItem(
    int listId,
    int productId,
    int priceKurus,
  ) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/price-lists/$listId/items/$productId',
      data: priceInputJson(priceKurus),
    );
    return priceListItemFromJson(response.data!);
  }

  @override
  Future<void> deleteItem(int listId, int productId) =>
      _dio.delete<void>('/price-lists/$listId/items/$productId');

  @override
  Future<PagedResult<CustomerPrice>> getCustomerPrices(
    String customerId, {
    String search = '',
    int page = 1,
    int pageSize = 30,
  }) async {
    final term = search.trim();
    final response = await _dio.get<Map<String, dynamic>>(
      '/customers/$customerId/prices',
      queryParameters: {
        'page': page,
        'pageSize': pageSize,
        if (term.isNotEmpty) 'q': term,
      },
    );
    return pagedResultFromJson(
      response.data ?? const {},
      customerPriceFromJson,
      pageSize: pageSize,
    );
  }

  @override
  Future<CustomerPrice> upsertCustomerPrice(
    String customerId,
    int productId,
    int priceKurus,
  ) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/customers/$customerId/prices/$productId',
      data: priceInputJson(priceKurus),
    );
    return customerPriceFromJson(response.data!);
  }

  @override
  Future<void> deleteCustomerPrice(String customerId, int productId) =>
      _dio.delete<void>('/customers/$customerId/prices/$productId');

  @override
  Future<List<ProductOption>> searchProducts(String term) async {
    final search = term.trim();
    if (search.isEmpty) return const [];
    final response = await _dio.get<Map<String, dynamic>>(
      '/products',
      queryParameters: {
        'search': search,
        'page': 1,
        'pageSize': _productResultLimit,
      },
    );
    return pagedResultFromJson(
      response.data ?? const {},
      productOptionFromJson,
      pageSize: _productResultLimit,
    ).items;
  }
}
