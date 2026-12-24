import 'package:dio/dio.dart';

import '../domain/catalog_admin_repository.dart';
import '../domain/catalog_filters.dart';
import 'product_dto.dart';

///   POST /brands, PUT ve DELETE /brands/{id}
///   POST /categories, PUT ve DELETE /categories/{id}
class ApiCatalogAdminRepository implements CatalogAdminRepository {
  ApiCatalogAdminRepository(this._dio);

  final Dio _dio;

  @override
  Future<Brand> createBrand(String name) async {
    final response = await _dio
        .post<Map<String, dynamic>>('/brands', data: {'name': name.trim()});
    return brandFromJson(response.data!);
  }

  @override
  Future<Brand> updateBrand(
    int id,
    String name, {
    required String rowVersion,
  }) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/brands/$id',
      data: {'name': name.trim(), 'rowVersion': rowVersion},
    );
    return brandFromJson(response.data!);
  }

  @override
  Future<void> deleteBrand(int id) => _dio.delete<void>('/brands/$id');

  @override
  Future<Category> createCategory(CategoryDraft draft) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/categories',
      data: _categoryJson(draft),
    );
    return categoryFromJson(response.data!);
  }

  @override
  Future<Category> updateCategory(
    int id,
    CategoryDraft draft, {
    required String rowVersion,
  }) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/categories/$id',
      data: {..._categoryJson(draft), 'rowVersion': rowVersion},
    );
    return categoryFromJson(response.data!);
  }

  @override
  Future<void> deleteCategory(int id) => _dio.delete<void>('/categories/$id');

  static Map<String, dynamic> _categoryJson(CategoryDraft d) => {
        'name': d.name.trim(),
        'parentId': d.parentId,
        'sortOrder': d.sortOrder,
      };
}
