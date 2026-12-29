import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/storage/token_storage.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/data/api_auth_repository.dart';
import 'package:katalog_siparis/features/auth/data/cookie_session_keeper.dart';
import 'package:katalog_siparis/features/auth/data/fake_auth_repository.dart';
import 'package:katalog_siparis/features/auth/domain/auth_repository.dart';
import 'package:katalog_siparis/features/auth/domain/auth_session.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';

import '../../helpers/auth_overrides.dart';

const _expired = AuthException('Süre doldu', sessionExpired: true);
const _offline = AuthException('Sunucuya bağlanılamadı.');

/// Cerezi olan tarayici gibi davranir: yenileme sonuclari sirayla verilir.
class _CookieServer extends FakeAuthRepository {
  final results = <Object>[];
  final sentTokens = <String?>[];
  bool reachable = true;
  int signOuts = 0;

  @override
  Future<AuthSession> refresh(String? refreshToken) async {
    sentTokens.add(refreshToken);
    final result = results.removeAt(0);
    if (result is AuthSession) return result;
    throw result;
  }

  @override
  Future<bool> signOut(String? refreshToken) async {
    if (!reachable) return false;
    signOuts++;
    return true;
  }
}

AuthSession _session(UserRole role, [String token = 'a1']) => AuthSession(
      user: demoUser(role),
      accessToken: token,
      accessTokenExpiresAt: DateTime.utc(2100),
      refreshTokenExpiresAt: DateTime.utc(2100),
    );

void main() {
  late InMemoryTokenStorage storage;
  late _CookieServer server;

  ProviderContainer container() {
    final c = ProviderContainer(overrides: [
      tokenStorageProvider.overrideWithValue(storage),
      authRepositoryProvider.overrideWithValue(server),
      sessionKeeperProvider.overrideWithValue(CookieSessionKeeper(
          storage: storage, repository: server, sharedWait: Duration.zero)),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    storage = InMemoryTokenStorage();
    server = _CookieServer();
  });

  test('acilista oturum cerezle geri gelir, depoya token yazilmaz', () async {
    storage.value = encodeSession(testSession(demoUser(UserRole.admin)));
    server.results.add(_session(UserRole.staff));

    final session = await container().read(authControllerProvider.future);

    expect(session!.user.role, UserRole.staff);
    expect(session.refreshToken, isNull);
    expect(server.sentTokens, [null]);
    expect(storage.value, isNull, reason: 'eski surumun kaydi silinir');
  });

  test('cerez yoksa giris yapilmamis', () async {
    server.results.addAll([_expired, _expired]);
    expect(await container().read(authControllerProvider.future), isNull);
  });

  test('baglanti yoksa hata doner, yeniden denenince oturum gelir', () async {
    server.results.addAll([_offline, _session(UserRole.staff)]);
    final c = container();

    await expectLater(
        c.read(authControllerProvider.future), throwsA(isA<AuthException>()));
    expect(c.read(authControllerProvider).hasValue, isFalse);

    c.invalidate(authControllerProvider);
    expect(await c.read(authControllerProvider.future), isNotNull);
  });

  test('diger sekme ayni anda yenilediyse ikinci deneme yeni cerezle gecer',
      () async {
    server.results.addAll(
        [_session(UserRole.staff), _expired, _session(UserRole.staff, 'a2')]);
    final c = container();
    await c.read(authControllerProvider.future);

    expect(await c.read(authControllerProvider.notifier).refreshTokens(), 'a2');
    expect(c.read(currentUserProvider), isNotNull);
  });

  test('iki kez reddedilirse cikis yapilir, baglanti hatasinda oturum kalir',
      () async {
    server.results
        .addAll([_session(UserRole.staff), _offline, _expired, _expired]);
    final c = container();
    await c.read(authControllerProvider.future);
    final auth = c.read(authControllerProvider.notifier);

    expect(await auth.refreshTokens(), isNull);
    expect(c.read(currentUserProvider), isNotNull);
    expect(await auth.refreshTokens(), isNull);
    expect(c.read(currentUserProvider), isNull);
  });

  test('baska sekmede farkli kullanici girdiyse istek onun adina tekrarlanmaz',
      () async {
    server.results
        .addAll([_session(UserRole.staff), _session(UserRole.admin, 'b1')]);
    final c = container();
    await c.read(authControllerProvider.future);

    expect(
        await c.read(authControllerProvider.notifier).refreshTokens(), isNull);
    expect(c.read(currentUserProvider)!.role, UserRole.admin);
  });

  test('giris ve cikis depoya token yazmaz', () async {
    server.results.addAll([_expired, _expired]);
    final c = container();
    await c.read(authControllerProvider.future);
    final auth = c.read(authControllerProvider.notifier);

    await auth.signIn(
        email: 'admin@katalog.local',
        password: FakeAuthRepository.demoPassword);
    expect(storage.value, isNull);

    await auth.signOut();
    expect(c.read(currentUserProvider), isNull);
    expect(server.signOuts, 1);
    expect(storage.value, isNull);
  });

  test('sunucuya ulasamadan cikan kullanici sonraki acilista geri gelmez',
      () async {
    server.results.add(_session(UserRole.staff));
    final c = container();
    await c.read(authControllerProvider.future);
    server.reachable = false;

    await c.read(authControllerProvider.notifier).signOut();
    expect(storage.value, CookieSessionKeeper.signedOutMark);

    // Hala baglanti yok: cerez denenmez.
    expect(await container().read(authControllerProvider.future), isNull);
    expect(server.sentTokens, hasLength(1));

    // Baglanti geldi: cerez sunucuda da kapatilir.
    server.reachable = true;
    expect(await container().read(authControllerProvider.future), isNull);
    expect(server.signOuts, 1);
    expect(storage.value, isNull);
  });

  test('cerez kipinde baslik ve withCredentials gider, token govdede yok',
      () async {
    final adapter = _Recorder();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.ornek.test'))
      ..httpClientAdapter = adapter;

    await ApiAuthRepository(dio, useCookie: true).refresh(null);
    await ApiAuthRepository(dio).refresh('r1');

    final [cookie, stored] = adapter.requests;
    expect(cookie.headers['X-Session-Mode'], 'cookie');
    expect(cookie.extra['withCredentials'], isTrue);
    expect(cookie.data, isEmpty);
    expect(stored.headers.containsKey('X-Session-Mode'), isFalse);
    expect(stored.data, {'refreshToken': 'r1'});
  });
}

class _Recorder implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    return ResponseBody.fromString(
      '{"accessToken":"a","accessTokenExpiresAt":"2100-01-01T00:00:00Z",'
      '"refreshTokenExpiresAt":"2100-01-01T00:00:00Z","user":{"id":1,'
      '"email":"a@b.c","fullName":"A","role":"Admin","customerId":null}}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType]
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
