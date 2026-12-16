import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Oturum bilgisinin (token'lar + kullanici) saklandigi yer.
///
/// Uygulamada flutter_secure_storage kullanilir: Android'de Keystore ile
/// sifrelenir. Web'de tarayici deposunda (WebCrypto ile sifreli) durur;
/// bu sayfadaki bir XSS acigina karsi tam koruma saglamaz (D-026).
/// SharedPreferences kullanilmaz (CLAUDE.md §8).
abstract interface class TokenStorage {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'auth_session';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);

  @override
  Future<void> delete() => _storage.delete(key: _key);
}

/// Testler icin bellekte saklama.
class InMemoryTokenStorage implements TokenStorage {
  InMemoryTokenStorage([this.value]);

  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async => this.value = value;

  @override
  Future<void> delete() async => value = null;
}

final tokenStorageProvider =
    Provider<TokenStorage>((ref) => SecureTokenStorage());
