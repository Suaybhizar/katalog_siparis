import 'package:dio/dio.dart';

import '../domain/product.dart';
import '../domain/product_repository.dart';
import 'product_dto.dart';

/// ASP.NET Core API ile calisir (USE_FAKE_API=false).
///   GET /products            -> urun listesi
///   GET /products/{barcode}  -> tek urun, yoksa 404
class ApiProductRepository implements ProductRepository {
  ApiProductRepository(this._dio);

  final Dio _dio;

  @override
  Future<List<Product>> getProducts() async {
    final response = await _dio.get<List<dynamic>>('/products');
    final data = response.data ?? const [];
    return data
        .map((e) => ProductDto.fromJson(e as Map<String, dynamic>).toDomain())
        .toList();
  }

  @override
  Future<Product?> getByBarcode(String barcode) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/products/${Uri.encodeComponent(barcode)}',
      );
      final data = response.data;
      return data == null ? null : ProductDto.fromJson(data).toDomain();
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }
}
