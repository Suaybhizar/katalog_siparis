import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/network/fake_problem.dart';
import '../domain/catalog_filters.dart';
import '../domain/product.dart';
import '../domain/product_image_upload.dart';
import '../domain/product_query.dart';
import '../domain/product_repository.dart';
import 'product_dto.dart';

/// ASP.NET Core API ile calisir (USE_FAKE_API=false).
///   GET /products?page&pageSize&search&brandId&categoryId&sort&customerId
///   GET /products?barcodes=a,b,c   (sepet, en fazla 100)
///   GET /products/{barcode}        (yoksa 404)
///   GET /brands, GET /categories
///   PUT /products/{barcode}/image  (multipart `file`; once GET /auth/me)
class ApiProductRepository implements ProductRepository {
  ApiProductRepository(this._dio);

  final Dio _dio;

  /// Yavas baglantida 2 MB'lik yukleme varsayilan sureleri asabilir.
  static const _uploadTimeout = Duration(seconds: 60);

  @override
  Future<ProductPage> getProducts(ProductQuery query) async {
    final search = query.search.trim();
    final response = await _dio.get<Map<String, dynamic>>(
      '/products',
      queryParameters: {
        'page': query.page,
        'pageSize': query.pageSize,
        if (search.isNotEmpty) 'search': search,
        if (query.brandId != null) 'brandId': query.brandId,
        if (query.categoryId != null) 'categoryId': query.categoryId,
        'sort': query.sort.apiValue,
        if (query.customerId != null) 'customerId': query.customerId,
      },
    );
    return productPageFromJson(response.data ?? const {});
  }

  @override
  Future<Product?> getByBarcode(String barcode, {String? customerId}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/products/${Uri.encodeComponent(barcode)}',
        queryParameters: {if (customerId != null) 'customerId': customerId},
      );
      final data = response.data;
      return data == null ? null : ProductDto.fromJson(data).toDomain();
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<List<Product>> getByBarcodes(
    Iterable<String> barcodes, {
    String? customerId,
  }) async {
    final unique = barcodes.toSet().toList();
    final result = <Product>[];
    // Sunucu tek istekte en fazla 100 barkod kabul eder.
    for (var i = 0; i < unique.length; i += ProductQuery.maxPageSize) {
      final chunk = unique.skip(i).take(ProductQuery.maxPageSize);
      final response = await _dio.get<Map<String, dynamic>>(
        '/products',
        queryParameters: {
          'barcodes': chunk.join(','),
          'pageSize': ProductQuery.maxPageSize,
          if (customerId != null) 'customerId': customerId,
        },
      );
      result.addAll(productPageFromJson(response.data ?? const {}).items);
    }
    return result;
  }

  @override
  Future<List<Brand>> getBrands() async {
    final response = await _dio.get<List<dynamic>>('/brands');
    return (response.data ?? const [])
        .map((e) => brandFromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<Category>> getCategories() async {
    final response = await _dio.get<List<dynamic>>('/categories');
    return (response.data ?? const [])
        .map((e) => categoryFromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<String> uploadImage(String barcode, Uint8List bytes) async {
    // Gonderilmeden denetlenir: sunucu buyuk istegi govdeyi okumadan reddedip
    // baglantiyi kapatir, 400 yaniti istemciye ulasmaz.
    final error = ProductImageUpload.validate(bytes);
    if (error != null) {
      throw fakeProblem(400, 'Gönderilen bilgiler geçersiz.', errors: {
        'file': [error],
      });
    }
    // Ayni sebeple suresi dolmus token dosyayla gonderilmez: govdesiz bir
    // istek 401 alirsa AuthInterceptor token'i yukleme oncesinde yeniler.
    await _dio.get<void>('/auth/me');
    final type = ProductImageType.detect(bytes)!;
    final response = await _dio.put<Map<String, dynamic>>(
      '/products/${Uri.encodeComponent(barcode)}/image',
      data: FormData.fromMap({
        'file': MultipartFile.fromBytes(
          bytes,
          filename: '$barcode.${type.extension}',
          contentType: DioMediaType.parse(type.mimeType),
        ),
      }),
      options: Options(
        sendTimeout: _uploadTimeout,
        receiveTimeout: _uploadTimeout,
      ),
    );
    return response.data!['imageUrl'] as String;
  }
}
