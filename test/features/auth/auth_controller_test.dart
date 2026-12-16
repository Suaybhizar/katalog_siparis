import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/network/api_client.dart';
import 'package:katalog_siparis/core/storage/token_storage.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/data/fake_auth_repository.dart';
import 'package:katalog_siparis/features/auth/domain/auth_repository.dart';
import 'package:katalog_siparis/features/auth/domain/auth_session.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';

import '../../helpers/auth_overrides.dart';

/// Yenileme cagrilarini sayar; sonucu testte belirlenir.
class _CountingRepository extends FakeAuthRepository {
  int refreshCalls = 0;
  Object? refreshError;
  Completer<void>? gate;

  /// Sunucu yanit vermeden hemen once calisir (or. diger sekme depoya yazar).
  void Function()? beforeResult;

  @override
  Future<AuthSession> refresh(String refreshToken) async {
    refreshCalls++;
    await gate?.future;
    beforeResult?.call();
    if (refreshError != null) throw refreshError!;
    return super.refresh(refreshToken);
  }
}

void main() {
  late InMemoryTokenStorage storage;
  late _CountingRepository repository;

  ProviderContainer container({Duration sharedWait = Duration.zero}) {
    final c = ProviderContainer(overrides: [
      tokenStorageProvider.overrideWithValue(storage),
      authRepositoryProvider.overrideWithValue(repository),
      sharedSessionWaitProvider.overrideWithValue(sharedWait),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    storage = InMemoryTokenStorage();
    repository = _CountingRepository();
  });

  test('kayitli oturum yoksa giris yapilmamis', () async {
    expect(await container().read(authControllerProvider.future), isNull);
  });

  test('kayitli oturum acilista ag istegi olmadan yuklenir', () async {
    storage.value = encodeSession(testSession(demoUser(UserRole.dealer)));

    final session = await container().read(authControllerProvider.future);

    expect(session!.user.role, UserRole.dealer);
    expect(session.user.customerId, 'C001');
    expect(repository.refreshCalls, 0);
  });

  test('refresh suresi dolmus veya bozuk kayit silinir', () async {
    final expired = testSession(demoUser(UserRole.staff));
    storage.value = encodeSession(AuthSession(
      user: expired.user,
      accessToken: 'a',
      accessTokenExpiresAt: DateTime.utc(2020),
      refreshToken: 'r',
      refreshTokenExpiresAt: DateTime.utc(2020),
    ));
    expect(await container().read(authControllerProvider.future), isNull);
    expect(storage.value, isNull);

    storage.value = '{bozuk';
    expect(await container().read(authControllerProvider.future), isNull);
    expect(storage.value, isNull);
  });

  test('giris oturumu cihaza yazar, cikis siler', () async {
    final c = container();
    await c.read(authControllerProvider.future);

    await c.read(authControllerProvider.notifier).signIn(
          email: ' Satis@Katalog.local ',
          password: FakeAuthRepository.demoPassword,
        );

    expect(c.read(currentUserProvider)!.role, UserRole.salesRep);
    final stored = jsonDecode(storage.value!) as Map<String, dynamic>;
    expect(stored['user']['role'], 'SalesRep');

    await c.read(authControllerProvider.notifier).signOut();
    expect(c.read(currentUserProvider), isNull);
    expect(storage.value, isNull);
  });

  test('hatali giris hata firlatir, oturum acilmaz', () async {
    final c = container();
    await c.read(authControllerProvider.future);

    await expectLater(
      c
          .read(authControllerProvider.notifier)
          .signIn(email: 'admin@katalog.local', password: 'yanlis'),
      throwsA(isA<AuthException>()
          .having((e) => e.message, 'message', 'E-posta veya şifre hatalı.')),
    );
    expect(c.read(currentUserProvider), isNull);
    expect(storage.value, isNull);
  });

  test('ayni anda iki yenileme tek istek yapar', () async {
    storage.value = encodeSession(testSession(demoUser(UserRole.admin)));
    final c = container();
    await c.read(authControllerProvider.future);
    repository.gate = Completer<void>();

    final notifier = c.read(authControllerProvider.notifier);
    final first = notifier.refreshTokens();
    final second = notifier.refreshTokens();
    repository.gate!.complete();

    final tokens = await Future.wait([first, second]);
    expect(repository.refreshCalls, 1);
    expect(tokens[0], isNotNull);
    expect(tokens[0], tokens[1]);
    expect(c.read(authControllerProvider).value!.accessToken, tokens[0]);
  });

  test('sunucu oturumu reddederse cikis yapilir', () async {
    storage.value = encodeSession(testSession(demoUser(UserRole.admin)));
    final c = container();
    await c.read(authControllerProvider.future);
    repository.refreshError =
        const AuthException('Süre doldu', sessionExpired: true);

    expect(
        await c.read(authControllerProvider.notifier).refreshTokens(), isNull);
    expect(c.read(currentUserProvider), isNull);
    expect(storage.value, isNull);
  });

  test('baglanti hatasinda oturum korunur', () async {
    storage.value = encodeSession(testSession(demoUser(UserRole.admin)));
    final c = container();
    await c.read(authControllerProvider.future);
    repository.refreshError = const AuthException('Sunucuya bağlanılamadı.');

    expect(
        await c.read(authControllerProvider.notifier).refreshTokens(), isNull);
    expect(c.read(currentUserProvider), isNotNull);
    expect(storage.value, isNotNull);
  });
  group('coklu sekme (D-029)', () {
    final admin = demoUser(UserRole.admin);

    /// Diger sekmenin yenileyip depoya yazdigi oturum.
    AuthSession otherTab({DateTime? refreshExpiresAt}) => AuthSession(
          user: admin,
          accessToken: 'sekme2-access',
          accessTokenExpiresAt: DateTime.utc(2100),
          refreshToken: 'sekme2-refresh',
          refreshTokenExpiresAt: refreshExpiresAt ?? DateTime.utc(2100),
        );

    test('baska sekme yenilediyse depodaki token kullanilir, istek yapilmaz',
        () async {
      storage.value = encodeSession(testSession(admin));
      final c = container();
      await c.read(authControllerProvider.future);
      storage.value = encodeSession(otherTab());

      final token =
          await c.read(authControllerProvider.notifier).refreshTokens();

      expect(token, 'sekme2-access');
      expect(repository.refreshCalls, 0);
      expect(c.read(authControllerProvider).value!.refreshToken,
          'sekme2-refresh');
    });

    test('401 sonrasi depoda daha yeni token varsa cikis yapilmaz', () async {
      storage.value = encodeSession(testSession(admin));
      final c = container();
      await c.read(authControllerProvider.future);
      // Iki sekme ayni anda yeniler: digeri kazanir ve depoya yazar,
      // bu sekme sunucudan 401 (tolerans) alir.
      repository
        ..beforeResult = () {
          storage.value = encodeSession(otherTab());
        }
        ..refreshError =
            const AuthException('Süre doldu', sessionExpired: true);

      final token =
          await c.read(authControllerProvider.notifier).refreshTokens();

      expect(token, 'sekme2-access');
      expect(repository.refreshCalls, 1);
      expect(c.read(currentUserProvider), isNotNull);
      expect(storage.value, isNotNull);
    });

    test('diger sekme biraz gec yazsa da beklenip kullanilir', () async {
      storage.value = encodeSession(testSession(admin));
      final c = container(sharedWait: const Duration(milliseconds: 50));
      await c.read(authControllerProvider.future);
      repository
        ..beforeResult = () {
          Future<void>.delayed(const Duration(milliseconds: 10),
              () => storage.value = encodeSession(otherTab()));
        }
        ..refreshError =
            const AuthException('Süre doldu', sessionExpired: true);

      final token =
          await c.read(authControllerProvider.notifier).refreshTokens();

      expect(token, 'sekme2-access');
      expect(c.read(currentUserProvider), isNotNull);
    });

    test('401 sonrasi depoda yeni token yoksa cikis yapilir', () async {
      storage.value = encodeSession(testSession(admin));
      final c = container();
      await c.read(authControllerProvider.future);
      repository.refreshError =
          const AuthException('Süre doldu', sessionExpired: true);

      expect(await c.read(authControllerProvider.notifier).refreshTokens(),
          isNull);
      expect(c.read(currentUserProvider), isNull);
      expect(storage.value, isNull);
    });

    test('depodaki oturumun suresi dolmussa kullanilmaz, cikis yapilir',
        () async {
      storage.value = encodeSession(testSession(admin));
      final c = container();
      await c.read(authControllerProvider.future);
      storage.value =
          encodeSession(otherTab(refreshExpiresAt: DateTime.utc(2020)));
      repository.refreshError =
          const AuthException('Süre doldu', sessionExpired: true);

      expect(await c.read(authControllerProvider.notifier).refreshTokens(),
          isNull);
      expect(repository.refreshCalls, 1);
      expect(c.read(currentUserProvider), isNull);
      expect(storage.value, isNull);
    });

    test('API istegi 401 alinca diger sekmenin tokeniyla tekrarlanir',
        () async {
      storage.value = encodeSession(testSession(admin));
      final c = container();
      await c.read(authControllerProvider.future);
      final server = _OnlyTokenServer('sekme2-access');
      final dio = c.read(dioProvider)..httpClientAdapter = server;
      storage.value = encodeSession(otherTab());

      final response = await dio.get<Object>('/orders');

      expect(response.statusCode, 200);
      expect(server.seenAuth, ['Bearer test-access-1', 'Bearer sekme2-access']);
      expect(repository.refreshCalls, 0);
    });

    test('diger sekme cikis yaptiysa bu sekme de cikar', () async {
      storage.value = encodeSession(testSession(admin));
      final c = container();
      await c.read(authControllerProvider.future);
      storage.value = null;
      repository.refreshError =
          const AuthException('Süre doldu', sessionExpired: true);

      expect(await c.read(authControllerProvider.notifier).refreshTokens(),
          isNull);
      expect(c.read(currentUserProvider), isNull);
    });
  });
}

/// Yalnizca verilen token'la 200 donen sahte sunucu.
class _OnlyTokenServer implements HttpClientAdapter {
  _OnlyTokenServer(this.token);
  final String token;
  final seenAuth = <Object?>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    seenAuth.add(options.headers['Authorization']);
    final ok = options.headers['Authorization'] == 'Bearer $token';
    return ResponseBody.fromString('{}', ok ? 200 : 401,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType]
        });
  }

  @override
  void close({bool force = false}) {}
}
