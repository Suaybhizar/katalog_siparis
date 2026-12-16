/// Derleme zamani ayarlari. --dart-define ile verilir:
///
///   flutter run -d chrome
///     -> ornek veri (varsayilan)
///   flutter run -d chrome --dart-define=USE_FAKE_API=false
///     -> gercek API, https://localhost:7001/api/v1 (backend https profili)
///   flutter run --dart-define=USE_FAKE_API=false \
///       --dart-define=API_BASE_URL=https://api.sirketadi.com/api/v1
abstract final class Env {
  /// true ise repository'ler ornek veriyle calisir, ag istegi yapilmaz.
  static const bool useFakeApi =
      bool.fromEnvironment('USE_FAKE_API', defaultValue: true);

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://localhost:7001/api/v1',
  );
}
