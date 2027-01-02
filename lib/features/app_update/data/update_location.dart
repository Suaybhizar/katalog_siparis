/// Yayinlarin adresi derlemede sabitlenir; indirilen hicbir bilgiden okunmaz.
/// Yalnizca deneme icin degistirilir: --dart-define=UPDATE_BASE_URL=...
const updateBaseUrl = String.fromEnvironment(
  'UPDATE_BASE_URL',
  defaultValue:
      'https://github.com/Suaybhizar/katalog-siparis-surumler/releases',
);

const updateManifestUrl = '$updateBaseUrl/latest/download/update.json';

/// [version] AppRelease'te dogrulanmistir (yalnizca rakam ve nokta).
String updatePackageUrl(String version) =>
    '$updateBaseUrl/download/v$version/katalog-siparis.apk';
