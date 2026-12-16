import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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

  @override
  Future<AuthSession> refresh(String refreshToken) async {
    refreshCalls++;
    await gate?.future;
    if (refreshError != null) throw refreshError!;
    return super.refresh(refreshToken);
  }
}

void main() {
  late InMemoryTokenStorage storage;
  late _CountingRepository repository;

  ProviderContainer container() {
    final c = ProviderContainer(overrides: [
      tokenStorageProvider.overrideWithValue(storage),
      authRepositoryProvider.overrideWithValue(repository),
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
}
