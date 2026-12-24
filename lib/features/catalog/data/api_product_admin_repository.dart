import 'package:dio/dio.dart';

import '../../../core/paging/paged_result.dart';
import '../../../core/paging/paged_result_dto.dart';
import '../domain/admin_product.dart';
import '../domain/product_admin_repository.dart';
import 'admin_product_dto.dart';

///   GET    /admin/products?page&pageSize&search&brandId&categoryId&isActive
///   POST   /admin/products        (201 yeni, 200 geri getirildi, 409)
///   GET, PUT, DELETE /admin/products/{id}
class ApiProductAdminRepository implements ProductAdminRepository {
  ApiProductAdminRepository(this._dio);

  final Dio _dio;

  static const _path = '/admin/products';

  @override
  Future<PagedResult<AdminProduct>> getProducts(AdminProductQuery query) async {
    final search = query.search.trim();
    final response = await _dio.get<Map<String, dynamic>>(
      _path,
      queryParameters: {
        'page': query.page,
        'pageSize': query.pageSize,
        if (search.isNotEmpty) 'search': search,
        if (query.brandId != null) 'brandId': query.brandId,
        if (query.categoryId != null) 'categoryId': query.categoryId,
        if (query.isActive != null) 'isActive': query.isActive,
      },
    );
    return pagedResultFromJson(
      response.data ?? const {},
      adminProductFromJson,
      pageSize: query.pageSize,
    );
  }

  @override
  Future<AdminProduct> getProduct(int id) async {
    final response = await _dio.get<Map<String, dynamic>>('$_path/$id');
    return adminProductFromJson(response.data!);
  }

  @override
  Future<AdminProduct> createProduct(ProductDraft draft) async {
    final response = await _dio.post<Map<String, dynamic>>(
      _path,
      data: productDraftToJson(draft),
    );
    return adminProductFromJson(response.data!);
  }

  @override
  Future<AdminProduct> updateProduct(
    int id,
    ProductDraft draft, {
    required String rowVersion,
  }) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '$_path/$id',
      data: productDraftToJson(draft, rowVersion: rowVersion),
    );
    return adminProductFromJson(response.data!);
  }

  @override
  Future<void> deleteProduct(int id) => _dio.delete<void>('$_path/$id');
}
