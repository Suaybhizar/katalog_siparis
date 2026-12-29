import 'package:dio/dio.dart';

import '../../../core/paging/paged_result.dart';
import '../../../core/paging/paged_result_dto.dart';
import '../domain/customer_detail.dart';
import '../domain/customer_query.dart';
import '../domain/customer_repository.dart';
import '../domain/deleted_customer.dart';
import 'customer_dto.dart';

/// ASP.NET Core API ile calisir (USE_FAKE_API=false).
///   GET /customers?page&pageSize&q&isActive
///   GET /customers/{id}, POST /customers, PUT/DELETE /customers/{id}
///   GET /customers/deleted?page&pageSize&q, POST /customers/{id}/anonymize
///   GET /price-lists, GET /users?role=SalesRep&isActive=true (seciciler)
class ApiCustomerRepository
    implements CustomerRepository, DeletedCustomerRepository {
  ApiCustomerRepository(this._dio);

  final Dio _dio;

  @override
  Future<CustomerPage> getCustomers(CustomerQuery query) async {
    final search = query.search.trim();
    final response = await _dio.get<Map<String, dynamic>>(
      '/customers',
      queryParameters: {
        'page': query.page,
        'pageSize': query.pageSize,
        if (search.isNotEmpty) 'q': search,
        if (query.activeOnly) 'isActive': true,
      },
    );
    return customerPageFromJson(response.data ?? const {});
  }

  @override
  Future<CustomerDetail> getCustomer(String id) async {
    final response = await _dio.get<Map<String, dynamic>>('/customers/$id');
    return customerDetailFromJson(response.data!);
  }

  @override
  Future<CustomerDetail> createCustomer(CustomerDraft draft) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/customers',
      data: createCustomerJson(draft),
    );
    return customerDetailFromJson(response.data!);
  }

  @override
  Future<CustomerDetail> updateCustomer(
    String id,
    CustomerDraft draft, {
    required String rowVersion,
  }) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/customers/$id',
      data: updateCustomerJson(draft, rowVersion),
    );
    return customerDetailFromJson(response.data!);
  }

  @override
  Future<void> deleteCustomer(String id) => _dio.delete<void>('/customers/$id');

  @override
  Future<PagedResult<DeletedCustomer>> getDeletedCustomers({
    String search = '',
    int page = 1,
  }) async {
    const pageSize = 30;
    final response = await _dio.get<Map<String, dynamic>>(
      '/customers/deleted',
      queryParameters: {
        'page': page,
        'pageSize': pageSize,
        if (search.isNotEmpty) 'q': search,
      },
    );
    return pagedResultFromJson(
      response.data ?? const {},
      deletedCustomerFromJson,
      pageSize: pageSize,
    );
  }

  @override
  Future<void> anonymizeCustomer(String id, {required String rowVersion}) =>
      _dio.post<void>(
        '/customers/$id/anonymize',
        data: {'rowVersion': rowVersion},
      );

  @override
  Future<List<LookupOption>> getPriceListOptions() => _allPages(
        '/price-lists',
        const {},
        priceListOptionFromJson,
      );

  @override
  Future<List<LookupOption>> getSalesRepOptions() => _allPages(
        '/users',
        const {'role': 'SalesRep', 'isActive': true},
        userOptionFromJson,
      );

  /// Secici listeleri kisadir ama sunucu sayfalar; tumu toplanir.
  Future<List<LookupOption>> _allPages(
    String path,
    Map<String, dynamic> filters,
    LookupOption Function(Map<String, dynamic>) fromJson,
  ) async {
    final result = <LookupOption>[];
    for (var page = 1;; page++) {
      final response = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: {
          ...filters,
          'page': page,
          'pageSize': CustomerQuery.maxPageSize,
        },
      );
      final data = response.data ?? const {};
      final items = (data['items'] as List<dynamic>? ?? const [])
          .map((e) => fromJson(e as Map<String, dynamic>))
          .toList();
      result.addAll(items);
      final total = (data['totalCount'] as num?)?.toInt() ?? result.length;
      if (items.isEmpty || result.length >= total) return result;
    }
  }
}
