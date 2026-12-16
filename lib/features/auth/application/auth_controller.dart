import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/storage/token_storage.dart';
import '../data/api_auth_repository.dart';
import '../data/auth_session_dto.dart';
import '../data/fake_auth_repository.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_session.dart';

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
  return ApiAuthRepository(ref.watch(authDioProvider));
});

/// Saat; testlerde degistirilir.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Oturum durumu. null: giris yapilmamis. Acilista cihazdaki oturum okunur
/// (ag istegi yapilmaz); access token suresi dolmussa ilk istekte
/// interceptor yeniler.
final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthSession?>(AuthController.new);

/// Oturumdaki kullanici; giris yoksa null.
final currentUserProvider = Provider<AppUser?>((ref) {
  return ref.watch(authControllerProvider).valueOrNull?.user;
});

class AuthController extends AsyncNotifier<AuthSession?> {
  Future<String?>? _refreshing;

  TokenStorage get _storage => ref.read(tokenStorageProvider);
  AuthRepository get _repository => ref.read(authRepositoryProvider);

  @override
  Future<AuthSession?> build() async {
    final raw = await _storage.read();
    if (raw == null) return null;
    try {
      final session =
          AuthSessionDto.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      if (session.isRefreshExpired(ref.read(clockProvider)().toUtc())) {
        await _storage.delete();
        return null;
      }
      return session;
    } on Object {
      // Bozuk veya eski bicimde kayit: yeniden giris istenir.
      await _storage.delete();
      return null;
    }
  }

  /// Basarisizsa [AuthException] firlatir; durum degismez (giris ekrani
  /// hatayi kendisi gosterir, yonlendirme titremez).
  Future<void> signIn({required String email, required String password}) async {
    final session = await _repository.signIn(email: email, password: password);
    await _save(session);
  }

  Future<void> signOut() async {
    final session = state.valueOrNull;
    await _storage.delete();
    state = const AsyncData(null);
    if (session != null) await _repository.signOut(session.refreshToken);
  }

  /// Yeni access token dondurur; oturum gecersizse cikis yapar ve null
  /// dondurur. Ayni anda gelen cagrilar tek yenilemeyi bekler (refresh
  /// token tek kullanimlik oldugu icin ikinci yenileme oturumu kapatirdi).
  Future<String?> refreshTokens() =>
      _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<String?> _refresh() async {
    final session = state.valueOrNull;
    if (session == null) return null;
    try {
      final next = await _repository.refresh(session.refreshToken);
      await _save(next);
      return next.accessToken;
    } on AuthException catch (e) {
      if (e.sessionExpired) {
        await _storage.delete();
        state = const AsyncData(null);
      }
      return null;
    }
  }

  Future<void> _save(AuthSession session) async {
    await _storage.write(jsonEncode(AuthSessionDto.toJson(session)));
    state = AsyncData(session);
  }
}
