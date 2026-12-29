import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/storage/token_storage.dart';
import '../data/api_auth_repository.dart';
import '../data/cookie_session_keeper.dart';
import '../data/fake_auth_repository.dart';
import '../data/stored_session_keeper.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_session.dart';
import '../domain/session_keeper.dart';

/// Web'de gercek API ile oturum cerezde tutulur (D-054).
const _useCookie = kIsWeb && !Env.useFakeApi;

/// Yalnizca /auth uclari icin: token eklemez, 401'de yenileme denemez.
final authDioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: {'Accept': 'application/json'},
    ),
  );
  ref.onDispose(dio.close);
  return dio;
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (Env.useFakeApi) return FakeAuthRepository();
  return ApiAuthRepository(ref.watch(authDioProvider), useCookie: _useCookie);
});

/// Saat; testlerde degistirilir.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Sunucu yenilemeyi reddettiginde yeniden bakmadan once beklenen sure.
/// Ayni anda yenileyen diger sekme yanitini henuz almamis olabilir (D-029).
final sharedSessionWaitProvider =
    Provider<Duration>((ref) => const Duration(milliseconds: 500));

final sessionKeeperProvider = Provider<SessionKeeper>((ref) {
  final storage = ref.watch(tokenStorageProvider);
  final repository = ref.watch(authRepositoryProvider);
  final sharedWait = ref.watch(sharedSessionWaitProvider);
  return _useCookie
      ? CookieSessionKeeper(
          storage: storage, repository: repository, sharedWait: sharedWait)
      : StoredSessionKeeper(
          storage: storage,
          repository: repository,
          clock: ref.watch(clockProvider),
          sharedWait: sharedWait);
});

/// Oturum durumu. null: giris yapilmamis. Hata: onceki oturum okunamadi
/// (web'de sunucuya ulasilamadi); acilis ekrani yeniden denetir.
final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthSession?>(AuthController.new);

/// Oturumdaki kullanici; giris yoksa null.
final currentUserProvider = Provider<AppUser?>((ref) {
  return ref.watch(authControllerProvider).valueOrNull?.user;
});

class AuthController extends AsyncNotifier<AuthSession?> {
  Future<String?>? _refreshing;

  SessionKeeper get _keeper => ref.read(sessionKeeperProvider);

  @override
  Future<AuthSession?> build() => _keeper.restore();

  /// Basarisizsa [AuthException] firlatir; durum degismez (giris ekrani
  /// hatayi kendisi gosterir, yonlendirme titremez).
  Future<void> signIn({required String email, required String password}) async {
    final session = await ref
        .read(authRepositoryProvider)
        .signIn(email: email, password: password);
    await _keeper.save(session);
    state = AsyncData(session);
  }

  Future<void> signOut() async {
    final session = state.valueOrNull;
    state = const AsyncData(null);
    await _keeper.end(session);
  }

  /// Yeni access token dondurur; oturum gecersizse cikis yapar ve null
  /// dondurur. Ayni anda gelen cagrilar tek yenilemeyi bekler (refresh
  /// token tek kullanimlik oldugu icin ikinci yenileme oturumu kapatirdi).
  Future<String?> refreshTokens() =>
      _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<String?> _refresh() async {
    final session = state.valueOrNull;
    if (session == null) return null;

    final AuthSession? next;
    try {
      next = await _keeper.renew(session);
    } on AuthException {
      return null; // Gecici hata: oturum korunur.
    }
    // Beklerken cikis yapildiysa oturum geri acilmaz.
    if (state.valueOrNull == null) return null;
    state = AsyncData(next);

    // Baska sekmede farkli kullanici girdi: arayuz ona gecer, ama onceki
    // kullanicinin yarim kalan istegi (or. siparis) onun adina tekrarlanmaz.
    if (next?.user.id != session.user.id) return null;
    return next!.accessToken;
  }
}
