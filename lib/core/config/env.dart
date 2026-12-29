import 'package:flutter/foundation.dart';

/// Derleme zamani ayarlari. --dart-define ile verilir:
///
///   flutter run -d chrome
///     -> ornek veri (debug/profile varsayilani)
///   flutter run -d chrome --dart-define=USE_FAKE_API=false
///     -> gercek API, https://localhost:7001/api/v1 (backend https profili)
///   flutter build apk --release --dart-define=API_BASE_URL=https://api.sirketadi.com/api/v1
///     -> release'te varsayilan gercek API; sahte mod acilamaz, adres zorunlu
///        ve https olmalidir (ensureSafeConfig)
abstract final class Env {
  /// true ise repository'ler ornek veriyle calisir, ag istegi yapilmaz.
  /// Release derlemede varsayilan false; true verilirse uygulama acilmaz.
  static const bool useFakeApi =
      bool.fromEnvironment('USE_FAKE_API', defaultValue: !kReleaseMode);

  /// Adres derlemede acikca verildi mi? Release'te varsayilana (localhost)
  /// dusmek kullanicinin telefonunda calismayan bir uygulama uretir.
  static const bool hasApiBaseUrl = bool.hasEnvironment('API_BASE_URL');

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://localhost:7001/api/v1',
  );
}

/// Ag disina cikmayan adresler; 10.0.2.2 emulatorden bilgisayardir.
const _localHosts = {'localhost', '127.0.0.1', '10.0.2.2'};

/// Release derlemede sahte veri modu acik olamaz: sahte modda giris
/// sifresiz demo hesaplarla yapilir ve hicbir veri sunucuya gitmez.
/// `main` bunu `runApp`'tan once cagirir; hata firlarsa uygulama acilmaz.
///
/// API adresi de acikca verilmeli ve https olmali: http'de sifre ve token
/// agda acik gider. Yalnizca bu makine ve Android emulatoru haric.
void ensureSafeConfig({
  required bool releaseMode,
  required bool useFakeApi,
  required bool hasApiBaseUrl,
  required String apiBaseUrl,
}) {
  if (!releaseMode) return;
  if (useFakeApi) {
    throw StateError('Release derlemede USE_FAKE_API açık olamaz. '
        '--dart-define=USE_FAKE_API=false ile derleyin.');
  }
  final uri = Uri.tryParse(apiBaseUrl);
  final secure = uri != null &&
      uri.host.isNotEmpty &&
      (uri.scheme == 'https' ||
          uri.scheme == 'http' && _localHosts.contains(uri.host));
  if (!hasApiBaseUrl || !secure) {
    throw StateError('Release derlemede API_BASE_URL https adresiyle '
        'verilmelidir: --dart-define=API_BASE_URL=https://.../api/v1');
  }
}
