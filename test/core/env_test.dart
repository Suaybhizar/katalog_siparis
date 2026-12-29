import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/config/env.dart';
import 'package:katalog_siparis/features/auth/data/fake_auth_repository.dart';

void main() {
  group('ensureSafeConfig', () {
    void check({
      bool release = true,
      bool fake = false,
      bool given = true,
      String url = 'https://api.ornek.com/api/v1',
    }) =>
        ensureSafeConfig(
            releaseMode: release,
            useFakeApi: fake,
            hasApiBaseUrl: given,
            apiBaseUrl: url);

    Matcher failsWith(String text) => throwsA(
        isA<StateError>().having((e) => e.message, 'message', contains(text)));

    test('release derlemede sahte mod acilmaz', () {
      expect(() => check(fake: true), failsWith('USE_FAKE_API'));
    });

    test('release derlemede https API ile acilir', () {
      expect(check, returnsNormally);
    });

    test('release derlemede adres verilmezse acilmaz', () {
      expect(() => check(given: false), failsWith('API_BASE_URL'));
    });

    test('release derlemede http yalnizca yerel adreste', () {
      for (final url in ['http://api.ornek.com/api/v1', '', '/api/v1']) {
        expect(() => check(url: url), failsWith('API_BASE_URL'), reason: url);
      }
      for (final host in [
        'localhost:5000',
        '127.0.0.1:5000',
        '10.0.2.2:5000'
      ]) {
        expect(() => check(url: 'http://$host/api/v1'), returnsNormally);
      }
    });

    test('debug derlemede sahte mod ve varsayilan adres serbest', () {
      expect(() => check(release: false, fake: true, given: false),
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
