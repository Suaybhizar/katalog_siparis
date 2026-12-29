import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import '../network/api_client.dart';
import '../network/fake_problem.dart';

const excelMimeType =
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/// Örnek veri modunda (sahte repository) dosya üretilemez.
Exception sampleDataHasNoFiles() =>
    fakeProblem(400, 'Örnek veri modunda dosya indirilemez.');

/// Sunucudan .xlsx indirir. Dosya istenince hata yanıtı da bayt gelir;
/// ProblemDetails mesajı gösterilebilsin diye JSON'a çevrilir.
Future<Uint8List> downloadExcel(
  Dio dio,
  String path, {
  Map<String, dynamic>? query,
}) async {
  try {
    final response = await dio.get<List<int>>(
      path,
      queryParameters: query,
      options: Options(
        responseType: ResponseType.bytes,
        // Büyük dosyayı sunucu hazırlarken yanıt başlamaz.
        receiveTimeout: const Duration(minutes: 2),
        headers: {'Accept': '$excelMimeType, application/json'},
      ),
    );
    return Uint8List.fromList(response.data!);
  } on DioException catch (e) {
    final data = e.response?.data;
    if (data is List<int>) {
      try {
        e.response!.data = jsonDecode(utf8.decode(data));
      } on FormatException {
        e.response!.data = null;
      }
    }
    rethrow;
  }
}

/// `/exports/...` uçlarından indirme (D-055). Rol ve kapsam sunucuda
/// uygulanır.
typedef ExcelExporter = Future<Uint8List> Function(
  String path, {
  Map<String, dynamic>? query,
});

final excelExporterProvider = Provider<ExcelExporter>((ref) {
  if (Env.useFakeApi) {
    return (path, {query}) async => throw sampleDataHasNoFiles();
  }
  final dio = ref.watch(dioProvider);
  return (path, {query}) => downloadExcel(dio, '/exports/$path', query: query);
});

/// Excel'i cihaza kaydeder (web'de indirir); vazgeçilirse false.
final excelSaverProvider =
    Provider<Future<bool> Function(String fileName, Uint8List bytes)>((ref) {
  return (fileName, bytes) async =>
      await FilePicker.saveFile(
        fileName: fileName,
        bytes: bytes,
        mimeType: excelMimeType,
      ) !=
      null;
});
