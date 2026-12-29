import 'package:flutter/foundation.dart';

import '../domain/auth_repository.dart';
import '../domain/auth_session.dart';
import '../domain/user_role.dart';

/// Ornek veriyle calisirken (USE_FAKE_API=true) demo girisi.
/// Gercek bir sistemin sifresi degildir; yalnizca sahte modda gecerlidir.
///
/// Demo sifresi ve hesaplari `kReleaseMode` sabitine bagli: release derlemede
/// derleyici bu metinleri pakete koymaz (tool/check_release_bundle.dart ile
/// denetlenir). Release'te sahte mod zaten acilmaz (ensureSafeConfig).
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  static const demoPassword = kReleaseMode ? '' : 'demo1234';

  static const demoUsers = kReleaseMode ? <AppUser>[] : _debugDemoUsers;

  static const _debugDemoUsers = [
    AppUser(
        id: 1,
        email: 'admin@katalog.local',
        fullName: 'Sistem Yöneticisi',
        role: UserRole.admin),
    AppUser(
        id: 2,
        email: 'personel@katalog.local',
        fullName: 'Örnek Personel',
        role: UserRole.staff),
    AppUser(
        id: 3,
        email: 'satis@katalog.local',
        fullName: 'Örnek Satış Temsilcisi',
        role: UserRole.salesRep),
    AppUser(
        id: 4,
        email: 'bayi@katalog.local',
        fullName: 'Örnek Bayi',
        role: UserRole.dealer,
        customerId: 'C001'),
  ];

  final DateTime Function() _clock;
  int _counter = 0;

  @override
  Future<AuthSession> signIn(
      {required String email, required String password}) async {
    final normalized = email.trim().toLowerCase();
    final user = demoUsers.where((u) => u.email == normalized).firstOrNull;
    if (user == null || demoPassword.isEmpty || password != demoPassword) {
      throw const AuthException('E-posta veya şifre hatalı.');
    }
    return _session(user);
  }

  @override
  Future<AuthSession> refresh(String? refreshToken) async {
    final id =
        int.tryParse((refreshToken ?? '').split('-').elementAtOrNull(2) ?? '');
    final user = demoUsers.where((u) => u.id == id).firstOrNull;
    if (user == null) {
      throw const AuthException(
          'Oturumunuzun süresi doldu, lütfen tekrar giriş yapın.',
          sessionExpired: true);
    }
    return _session(user);
  }

  @override
  Future<bool> signOut(String? refreshToken) async => true;

  AuthSession _session(AppUser user) {
    final now = _clock().toUtc();
    final n = ++_counter;
    return AuthSession(
      user: user,
      accessToken: 'fake-access-${user.id}-$n',
      accessTokenExpiresAt: now.add(const Duration(minutes: 15)),
      refreshToken: 'fake-refresh-${user.id}-$n',
      refreshTokenExpiresAt: now.add(const Duration(days: 14)),
    );
  }
}
