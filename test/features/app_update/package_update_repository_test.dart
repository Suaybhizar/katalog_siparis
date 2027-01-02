import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/app_update/data/package_update_repository.dart';
import 'package:katalog_siparis/features/app_update/data/update_location.dart';
import 'package:katalog_siparis/features/app_update/domain/app_update.dart';

/// Istekleri kaydeder, yaniti testin verdigi islev uretir.
class _Server implements HttpClientAdapter {
  _Server(this.respond);

  FutureOr<ResponseBody> Function(RequestOptions request) respond;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

final _package = Uint8List.fromList(List.generate(5000, (i) => i % 251));

Map<String, dynamic> _manifest({Object? version, Object? sha, Object? size}) =>
    {
      'version': version ?? '0.12.0',
      'buildNumber': 3,
      'sha256': sha ?? '${sha256.convert(_package)}',
      'size': size ?? _package.length,
      'notes': ['Yeni ekran'],
    };

AppRelease _release({String? sha, int? size}) =>
    AppRelease.fromJson(_manifest(sha: sha, size: size));

ResponseBody _bytes(List<int> bytes) => ResponseBody(
    Stream.fromIterable([
      for (var i = 0; i < bytes.length; i += 1000)
        Uint8List.fromList(bytes.sublist(
            i, i + 1000 > bytes.length ? bytes.length : i + 1000)),
    ]),
    200);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory cache;
  late _Server server;
  late PackageUpdateRepository repo;

  setUp(() {
    cache = Directory.systemTemp.createTempSync('guncelleme');
    server = _Server((_) => _bytes(_package));
    repo = PackageUpdateRepository(Dio()..httpClientAdapter = server,
        cacheDirectory: () async => cache);
  });
  tearDown(() => cache.deleteSync(recursive: true));

  Future<String> download(AppRelease release,
          {void Function(double)? onProgress, Future<void>? cancelled}) =>
      repo.download(release,
          onProgress: onProgress ?? (_) {},
          cancelled: cancelled ?? Completer<void>().future);

  List<String> files() => [
        for (final f in cache.listSync(recursive: true).whereType<File>())
          f.uri.pathSegments.last,
      ];

  Matcher failsWith(String text) => throwsA(isA<UpdateException>()
      .having((e) => e.message, 'message', contains(text)));

  group('surum bilgisi', () {
    void respond(Object body, [int status = 200]) =>
        server.respond = (_) => ResponseBody.fromString(
            body is String ? body : jsonEncode(body), status);

    test('sabit https adresten, oturum bilgisi olmadan okunur', () async {
      respond(_manifest());

      final release = (await repo.latest())!;

      expect(release.version, '0.12.0');
      expect(release.buildNumber, 3);
      expect(release.notes, ['Yeni ekran']);
      final request = server.requests.single;
      expect('${request.uri}', updateManifestUrl);
      expect(request.uri.scheme, 'https');
      expect(request.headers.keys.map((k) => k.toLowerCase()),
          isNot(contains('authorization')));
    });

    test('yayin yoksa (404) null', () async {
      respond('Not Found', 404);
      expect(await repo.latest(), isNull);
    });

    test('sunucu hatasi ve baglanti hatasi mesaj verir', () async {
      respond('', 500);
      await expectLater(repo.latest(), failsWith('ulaşılamadı'));
      server.respond = (r) =>
          throw DioException.connectionError(requestOptions: r, reason: 'yok');
      await expectLater(repo.latest(), failsWith('ulaşılamadı'));
    });

    test('bozuk veya adresi degistirebilecek bilgi reddedilir', () async {
      for (final body in <Object>[
        '<html>',
        '[]',
        _manifest(version: '../../kotu/1.0.0'),
        _manifest(version: '1.0.0/x'),
        _manifest(version: '1.0.0\n'),
        _manifest(sha: 'abc'),
        _manifest(size: -1),
        _manifest(size: AppRelease.maxSize + 1),
        {..._manifest(), 'buildNumber': '3'},
      ]) {
        respond(body);
        await expectLater(repo.latest(), failsWith('okunamadı'),
            reason: '$body');
      }
    });
  });

  group('indirme', () {
    test('dogrulanan dosya kaydedilir, ilerleme 1 olur', () async {
      final progress = <double>[];

      final path = await download(_release(), onProgress: progress.add);

      expect(File(path).readAsBytesSync(), _package);
      expect(files(), ['katalog-siparis-3.apk']);
      expect(progress.last, 1);
      expect('${server.requests.single.uri}', updatePackageUrl('0.12.0'));
    });

    test('dogrulanmis dosya yeniden indirilmez', () async {
      await download(_release());
      await download(_release());
      expect(server.requests, hasLength(1));
    });

    test('onbellekte degismis dosya yeniden indirilir', () async {
      final path = await download(_release());
      File(path).writeAsBytesSync(Uint8List(_package.length));

      await download(_release());

      expect(server.requests, hasLength(2));
      expect(File(path).readAsBytesSync(), _package);
    });

    test('ozeti tutmayan dosya silinir', () async {
      await expectLater(
          download(_release(sha: '0' * 64)), failsWith('doğrulanamadı'));
      expect(files(), isEmpty);
    });

    test('bildirilenden buyuk veya kucuk dosya reddedilir', () async {
      await expectLater(
          download(_release(size: 100)), failsWith('doğrulanamadı'));
      await expectLater(
          download(_release(size: 9000)), failsWith('doğrulanamadı'));
      expect(files(), isEmpty);
    });

    test('iptal edilince yarim dosya kalmaz', () async {
      final cancel = Completer<void>();
      final body = StreamController<Uint8List>();
      server.respond = (_) => ResponseBody(body.stream, 200);

      final result = download(_release(),
          onProgress: (_) => cancel.complete(), cancelled: cancel.future);
      body.add(_package.sublist(0, 1000));

      await expectLater(result, throwsA(isA<UpdateCancelled>()));
      expect(files(), isEmpty);
      body.close().ignore();
    });

    test('baglanti koparsa yarim dosya kalmaz', () async {
      server.respond = (_) => ResponseBody(
          Stream.multi((c) => c
            ..add(_package.sublist(0, 1000))
            ..addError(const HttpException('koptu'))
            ..close()),
          200);
      await expectLater(download(_release()), failsWith('ulaşılamadı'));
      expect(files(), isEmpty);
    });
  });

  group('kurulum', () {
    void platform(Future<Object?> Function(MethodCall call)? handler) =>
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(PackageUpdateRepository.channel, handler);
    tearDown(() => platform(null));

    test('dosya yolunu Android tarafina verir', () async {
      MethodCall? received;
      platform((call) async {
        received = call;
        return null;
      });
      await repo.install('/x.apk');
      expect(received!.method, 'install');
      expect(received!.arguments, {'path': '/x.apk'});
    });

    test('red nedenleri Turkce mesaja cevrilir', () async {
      for (final (code, text) in [
        ('signature', 'imzası'),
        ('package', 'yeni sürümü değil'),
        ('version', 'yeni sürümü değil'),
        ('unavailable', 'açılamadı'),
      ]) {
        platform((_) async => throw PlatformException(code: code));
        await expectLater(repo.install('/x.apk'), failsWith(text));
      }
      platform((_) async => throw PlatformException(code: 'permission'));
      await expectLater(
          repo.install('/x.apk'), throwsA(isA<InstallPermissionRequired>()));
      platform(null);
      await expectLater(repo.install('/x.apk'), failsWith('kurulum yok'));
    });
  });

  test('web surum bilgisi', () {
    final release = AppRelease.fromWebJson(
        {'app_name': 'x', 'version': '0.12.0', 'build_number': '3'});
    expect((release.version, release.buildNumber), ('0.12.0', 3));
    expect(() => AppRelease.fromWebJson({'version': '0.12.0'}),
        failsWith('okunamadı'));
  });
}
