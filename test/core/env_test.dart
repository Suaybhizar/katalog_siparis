import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/config/env.dart';
import 'package:katalog_siparis/features/auth/data/fake_auth_repository.dart';

void main() {
  group('ensureSafeConfig', () {
    test('release derlemede sahte mod acilmaz', () {
      expect(
        () => ensureSafeConfig(releaseMode: true, useFakeApi: true),
        throwsA(isA<StateError>().having(
            (e) => e.message, 'message', contains('USE_FAKE_API'))),
      );
    });

    test('release derlemede gercek API ile acilir', () {
      expect(() => ensureSafeConfig(releaseMode: true, useFakeApi: false),
          returnsNormally);
    });

    test('debug derlemede sahte mod acilir', () {
      expect(() => ensureSafeConfig(releaseMode: false, useFakeApi: true),
          returnsNormally);
      expect(() => ensureSafeConfig(releaseMode: false, useFakeApi: false),
          returnsNormally);
    });
  });

  test('demo sifresi ve hesaplari release sabitine bagli', () {
    // Testler debug modda calisir; release paketinde bu degerlerin olmadigi
    // tool/check_release_bundle.dart ile derleme ciktisinda denetlenir.
    expect(kReleaseMode, isFalse);
    expect(FakeAuthRepository.demoPassword, isNotEmpty);
    expect(FakeAuthRepository.demoUsers, hasLength(4));
  });
}
