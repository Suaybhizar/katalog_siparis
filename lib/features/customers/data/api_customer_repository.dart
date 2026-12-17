import 'package:dio/dio.dart';

import '../domain/customer_query.dart';
import '../domain/customer_repository.dart';
import 'customer_dto.dart';

/// ASP.NET Core API ile calisir (USE_FAKE_API=false).
///   GET /customers?page&pageSize&q&isActive
class ApiCustomerRepository implements CustomerRepository {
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
}
