import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:katalog_siparis/core/storage/token_storage.dart';
import 'package:katalog_siparis/features/auth/data/auth_session_dto.dart';
import 'package:katalog_siparis/features/auth/data/fake_auth_repository.dart';
import 'package:katalog_siparis/features/auth/domain/auth_session.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';

import 'fake_api.dart';

/// Demo kullanicilardan verilen roldeki.
AppUser demoUser(UserRole role) =>
    FakeAuthRepository.demoUsers.firstWhere((u) => u.role == role);

AuthSession testSession(AppUser user) => AuthSession(
      user: user,
      accessToken: 'test-access-${user.id}',
      accessTokenExpiresAt: DateTime.utc(2100),
      refreshToken: 'fake-refresh-${user.id}-0',
      refreshTokenExpiresAt: DateTime.utc(2100),
    );

String encodeSession(AuthSession session) =>
    jsonEncode(AuthSessionDto.toJson(session));

/// Uygulama, ornek veriyle ve cihazda kayitli oturumla acilir (giris on kosulu).
List<Override> signedInAs(UserRole role) => [
      ...fakeApi(),
      tokenStorageProvider.overrideWithValue(
        InMemoryTokenStorage(encodeSession(testSession(demoUser(role)))),
      ),
    ];

/// Uygulama ornek veriyle, oturumsuz acilir.
List<Override> signedOut([InMemoryTokenStorage? storage]) => [
      ...fakeApi(),
      tokenStorageProvider.overrideWithValue(storage ?? InMemoryTokenStorage()),
    ];
