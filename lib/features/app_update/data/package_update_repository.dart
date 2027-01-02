import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';

import '../domain/app_update.dart';
import '../domain/update_repository.dart';
import 'update_location.dart';

/// Android: paketi indirir, dogrular ve kurulum ekranina verir.
///
/// Paket adi, surum ve imza denetimi AppUpdateChannel.kt'dedir. [_dio]
/// oturum token'i tasimaz: istekler GitHub'a gider.
class PackageUpdateRepository implements UpdateRepository {
  PackageUpdateRepository(this._dio, {required this.cacheDirectory});

  static const channel = MethodChannel('katalog_siparis/app_update');

  static const _connectionMessage =
      'Güncelleme sunucusuna ulaşılamadı. İnternet bağlantınızı kontrol edip '
      'tekrar deneyin.';

  final Dio _dio;

  /// Uygulamanin ozel onbellegi; baska uygulama okuyamaz ve degistiremez.
  final Future<Directory> Function() cacheDirectory;

  @override
  bool get needsDownload => true;

  @override
  Future<AppRelease?> latest() async {
    final Response<String> response;
    try {
      response = await _dio.get<String>(updateManifestUrl,
          options: Options(responseType: ResponseType.plain));
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw const UpdateException(_connectionMessage);
    }
    try {
      return AppRelease.fromJson(
          jsonDecode(response.data ?? '') as Map<String, dynamic>);
    } on UpdateException {
      rethrow;
    } on Object {
      throw const UpdateException('Güncelleme bilgisi okunamadı.');
    }
  }

  @override
  Future<String> download(
    AppRelease release, {
    required void Function(double progress) onProgress,
    required Future<void> cancelled,
  }) async {
    try {
      return await _download(release, onProgress, cancelled);
    } on FileSystemException {
      throw const UpdateException(
          'Dosya telefona yazılamadı. Boş alanı kontrol edip tekrar deneyin.');
    }
  }

  Future<String> _download(
    AppRelease release,
    void Function(double progress) onProgress,
    Future<void> cancelled,
  ) async {
    final folder = Directory('${(await cacheDirectory()).path}/updates');
    final target =
        File('${folder.path}/katalog-siparis-${release.buildNumber}.apk');
    if (await _matches(target, release)) return target.path;

    // Onceki surumlerin ve yarim kalan indirmenin dosyalari.
    if (await folder.exists()) await folder.delete(recursive: true);
    await folder.create(recursive: true);

    final token = CancelToken();
    cancelled.then((_) => token.cancel()).ignore();

    final part = File('${target.path}.part');
    final output = part.openWrite();
    final digest = _DigestSink();
    final hash = sha256.startChunkedConversion(digest);
    var received = 0;
    try {
      final response = await _dio.get<ResponseBody>(
        updatePackageUrl(release.version),
        cancelToken: token,
        options: Options(responseType: ResponseType.stream),
      );
      await output.addStream(response.data!.stream.map((chunk) {
        received += chunk.length;
        if (received > release.size) throw const _Mismatch();
        hash.add(chunk);
        onProgress(received / release.size);
        return chunk;
      }));
      await output.flush();
      await output.close();
      hash.close();
      if (received != release.size || '${digest.value}' != release.sha256) {
        throw const _Mismatch();
      }
      // Yalnizca dogrulanan dosya kurulabilir adini alir.
      await part.rename(target.path);
      return target.path;
    } on Object catch (e) {
      await _discard(output, folder);
      if (token.isCancelled) throw const UpdateCancelled();
      if (e is _Mismatch) {
        throw const UpdateException(
            'İndirilen dosya doğrulanamadı ve silindi. Tekrar deneyin.');
      }
      if (e is FileSystemException) rethrow;
      throw const UpdateException(_connectionMessage);
    }
  }

  static Future<bool> _matches(File file, AppRelease release) async {
    if (!await file.exists() || await file.length() != release.size) {
      return false;
    }
    return '${await sha256.bind(file.openRead()).first}' == release.sha256;
  }

  static Future<void> _discard(IOSink output, Directory folder) async {
    try {
      await output.close();
    } on Object {
      // Yazma hatasi zaten bildiriliyor.
    }
    try {
      await folder.delete(recursive: true);
    } on FileSystemException {
      // Onbellegi sistem de temizler.
    }
  }

  @override
  Future<void> install(String path) async {
    try {
      await channel.invokeMethod<void>('install', {'path': path});
    } on PlatformException catch (e) {
      throw switch (e.code) {
        'permission' => const InstallPermissionRequired(),
        'signature' => const UpdateException(
            'Paketin imzası bu uygulamayla aynı değil; kurulmadı. '
            'Yöneticinize haber verin.'),
        'package' || 'version' => const UpdateException(
            'İndirilen paket bu uygulamanın yeni sürümü değil; kurulmadı.'),
        _ => const UpdateException('Kurulum ekranı açılamadı.'),
      };
    } on MissingPluginException {
      throw const UpdateException('Bu cihazda uygulama içi kurulum yok.');
    }
  }

  @override
  Future<void> openInstallSettings() async {
    try {
      await channel.invokeMethod<void>('openInstallSettings');
    } on PlatformException {
      throw const UpdateException('Ayar sayfası açılamadı.');
    }
  }
}

class _Mismatch implements Exception {
  const _Mismatch();
}

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
