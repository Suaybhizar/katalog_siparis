import 'package:flutter/foundation.dart';

/// Derleme zamani ayarlari. --dart-define ile verilir:
///
///   flutter run -d chrome
///     -> ornek veri (debug/profile varsayilani)
///   flutter run -d chrome --dart-define=USE_FAKE_API=false
///     -> gercek API, https://localhost:7001/api/v1 (backend https profili)
///   flutter build apk --release --dart-define=API_BASE_URL=https://api.sirketadi.com/api/v1
///     -> release'te varsayilan gercek API; sahte mod acilamaz (ensureSafeConfig)
abstract final class Env {
  /// true ise repository'ler ornek veriyle calisir, ag istegi yapilmaz.
  /// Release derlemede varsayilan false; true verilirse uygulama acilmaz.
  static const bool useFakeApi =
      bool.fromEnvironment('USE_FAKE_API', defaultValue: !kReleaseMode);

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://localhost:7001/api/v1',
  );
}

/// Release derlemede sahte veri modu acik olamaz: sahte modda giris
/// sifresiz demo hesaplarla yapilir ve hicbir veri sunucuya gitmez.
/// `main` bunu `runApp`'tan once cagirir; hata firlarsa uygulama acilmaz.
void ensureSafeConfig({required bool releaseMode, required bool useFakeApi}) {
  if (releaseMode && useFakeApi) {
    throw StateError(
        'Release derlemede USE_FAKE_API açık olamaz. '
        '--dart-define=USE_FAKE_API=false ile derleyin.');
  }
}
