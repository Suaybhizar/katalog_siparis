import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/network/fake_problem.dart';
import '../../../core/paging/paged_result.dart';
import '../../../core/paging/paged_result_dto.dart';
import '../domain/import_job.dart';
import '../domain/import_repository.dart';
import 'import_dto.dart';

///   POST /imports/products  (multipart `file`)
///   POST /imports/prices    (multipart `file`, `priceListId`)
///   GET  /imports?page&pageSize, /imports/{id}
///   GET  /imports/{id}/errors.xlsx, /imports/templates/{products|prices}
class ApiImportRepository implements ImportRepository {
  ApiImportRepository(this._dio);

  final Dio _dio;

  /// Sunucu yaniti butun satirlar islenince gonderir: 5.000 satir
  /// gelistirme bilgisayarinda 16 sn surdu, yavas sunucuda cok daha uzun
  /// olabilir. Varsayilan 15 sn'lik sure burada kullanilamaz.
  static const processingTimeout = Duration(minutes: 15);
  static const _sendTimeout = Duration(minutes: 3);
  static const _downloadTimeout = Duration(seconds: 60);

  @override
  Future<ImportJob> importProducts(ExcelFile file) =>
      _upload(ImportType.product, file);

  @override
  Future<ImportJob> importPrices(ExcelFile file, {required int priceListId}) =>
      _upload(ImportType.price, file, priceListId: priceListId);

  Future<ImportJob> _upload(
    ImportType type,
    ExcelFile file, {
    int? priceListId,
  }) async {
    // Buyuk istegi sunucu govdeyi okumadan kapatir, 400 istemciye ulasmaz.
    final error = file.validate();
    if (error != null) {
      throw fakeProblem(400, 'Gönderilen bilgiler geçersiz.', errors: {
        'file': [error],
      });
    }
    // Suresi dolmus token dosyayla gonderilmesin (gorsel yuklemedeki gibi).
    await _dio.get<void>('/auth/me');
    final response = await _dio.post<Map<String, dynamic>>(
      '/imports/${type.path}',
      data: FormData.fromMap({
        if (priceListId != null) 'priceListId': '$priceListId',
        'file': MultipartFile.fromBytes(
          file.bytes,
          filename: file.name,
          contentType: DioMediaType.parse(ExcelFile.mimeType),
        ),
      }),
      options: Options(
        sendTimeout: _sendTimeout,
        receiveTimeout: processingTimeout,
      ),
    );
    return importJobFromJson(response.data!);
  }

  @override
  Future<PagedResult<ImportJobSummary>> getJobs({
    int page = 1,
    int pageSize = 30,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/imports',
      queryParameters: {'page': page, 'pageSize': pageSize},
    );
    return pagedResultFromJson(
      response.data ?? const {},
      importJobSummaryFromJson,
      pageSize: pageSize,
    );
  }

  @override
  Future<ImportJob> getJob(int id) async {
    final response = await _dio.get<Map<String, dynamic>>('/imports/$id');
    return importJobFromJson(response.data!);
  }

  @override
  Future<Uint8List> downloadErrors(int id) =>
      _download('/imports/$id/errors.xlsx');

  @override
  Future<Uint8List> downloadTemplate(ImportType type) =>
      _download('/imports/templates/${type.path}');

  Future<Uint8List> _download(String path) async {
    try {
      final response = await _dio.get<List<int>>(
        path,
        options: Options(
          responseType: ResponseType.bytes,
          receiveTimeout: _downloadTimeout,
          headers: {'Accept': '${ExcelFile.mimeType}, application/json'},
        ),
      );
      return Uint8List.fromList(response.data!);
    } on DioException catch (e) {
      _decodeProblem(e.response);
      rethrow;
    }
  }

  /// Dosya istenince hata yaniti da bayt gelir; ProblemDetails mesaji
  /// gosterilebilsin diye JSON'a cevrilir.
  static void _decodeProblem(Response<dynamic>? response) {
    final data = response?.data;
    if (response == null || data is! List<int>) return;
    try {
      response.data = jsonDecode(utf8.decode(data));
    } on FormatException {
      response.data = null;
    }
  }
}
