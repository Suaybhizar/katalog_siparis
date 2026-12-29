import 'dart:convert';

import '../../../core/storage/token_storage.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_session.dart';
import '../domain/session_keeper.dart';
import 'auth_session_dto.dart';

/// Android (ve ornek veri modu): oturum cihazin guvenli deposunda.
///
/// Depo birden cok acik ornek arasinda paylasilabilir; baska biri token'i
/// yenilemis olabilir. Bu yuzden once, sunucu reddederse bir kez daha depoya
/// bakilir; orada daha yeni bir oturum varsa o kullanilir (D-029).
class StoredSessionKeeper implements SessionKeeper {
  StoredSessionKeeper({
    required this.storage,
    required this.repository,
    required this.clock,
    required this.sharedWait,
  });

  final TokenStorage storage;
  final AuthRepository repository;
  final DateTime Function() clock;
  final Duration sharedWait;

  /// Ag istegi yapilmaz; access token suresi dolmussa ilk istekte yenilenir.
  @override
  Future<AuthSession?> restore() async {
    final session = await _read();
    // Suresi dolmus, bozuk veya eski bicimde kayit: yeniden giris istenir.
    if (session == null) {
      try {
        await storage.delete();
      } on Object {
        // Depo okunamiyorsa silinemeyebilir de; giris ekrani yine acilir.
      }
    }
    return session;
  }

  @override
  Future<void> save(AuthSession session) =>
      storage.write(jsonEncode(AuthSessionDto.toJson(session)));

  @override
  Future<AuthSession?> renew(AuthSession current) async {
    final shared = await _newerThan(current);
    if (shared != null) return shared;

    try {
      final next = await repository.refresh(current.refreshToken);
      await save(next);
      return next;
    } on AuthException catch (e) {
      if (!e.sessionExpired) rethrow;
      if (sharedWait > Duration.zero) await Future<void>.delayed(sharedWait);
      final newer = await _newerThan(current);
      if (newer == null) await storage.delete();
      return newer;
    }
  }

  @override
  Future<void> end(AuthSession? session) async {
    await storage.delete();
    if (session != null) await repository.signOut(session.refreshToken);
  }

  Future<AuthSession?> _newerThan(AuthSession current) async {
    final stored = await _read();
    return stored?.refreshToken == current.refreshToken ? null : stored;
  }

  /// Depodaki kullanilabilir oturum.
  Future<AuthSession?> _read() async {
    try {
      final raw = await storage.read();
      if (raw == null) return null;
      final session =
          AuthSessionDto.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      final usable = session.refreshToken != null &&
          !session.isRefreshExpired(clock().toUtc());
      return usable ? session : null;
    } on Object {
      return null;
    }
  }
}
