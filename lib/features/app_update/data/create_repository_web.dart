import 'dart:convert';
import 'dart:js_interop';

import 'package:dio/dio.dart';

import '../domain/app_update.dart';
import '../domain/update_repository.dart';

@JS('document.baseURI')
external String get _baseUri;

@JS('location.reload')
external void _reload();

UpdateRepository createUpdateRepository(Dio dio) => WebUpdateRepository(dio);

/// Web: sunucudaki surum yeniyse sayfayi yenilemek yeter.
class WebUpdateRepository implements UpdateRepository {
  WebUpdateRepository(this._dio);

  final Dio _dio;

  @override
  bool get needsDownload => false;

  @override
  Future<AppRelease?> latest() async {
    try {
      // Sorgu parcasi tarayici onbellegini atlar.
      final url = Uri.parse(_baseUri)
          .resolve('version.json?t=${DateTime.now().millisecondsSinceEpoch}');
      final response = await _dio.get<String>('$url',
          options: Options(responseType: ResponseType.plain));
      return AppRelease.fromWebJson(
          jsonDecode(response.data ?? '') as Map<String, dynamic>);
    } on UpdateException {
      rethrow;
    } on Object {
      throw const UpdateException(
          'Sürüm bilgisi alınamadı. Bağlantınızı kontrol edip tekrar deneyin.');
    }
  }

  @override
  Future<String> download(
    AppRelease release, {
    required void Function(double progress) onProgress,
    required Future<void> cancelled,
  }) async =>
      '';

  @override
  Future<void> install(String path) async => _reload();

  @override
  Future<void> openInstallSettings() async {}
}
