/// Yayinlanmis surum.
class AppRelease {
  const AppRelease({
    required this.version,
    required this.buildNumber,
    this.notes = const [],
    this.sha256 = '',
    this.size = 0,
  });

  /// "0.12.0"
  final String version;

  /// Artan tam sayi; hangi surumun yeni oldugunu bu belirler.
  final int buildNumber;

  /// Yenilikler, satir satir.
  final List<String> notes;

  /// Paketin ozeti (kucuk harf onaltilik) ve bayt boyutu; web'de bos.
  final String sha256;
  final int size;

  static final _version = RegExp(r'^\d{1,4}\.\d{1,4}\.\d{1,4}$');
  static final _sha256 = RegExp(r'^[0-9a-f]{64}$');

  /// Indirilebilecek en buyuk paket: bozuk veya kotu niyetli bir kayit
  /// telefonun deposunu doldurmasin.
  static const maxSize = 300 * 1024 * 1024;

  static const _maxNotes = 60;
  static const _maxNoteLength = 300;

  /// update.json. Surum adresin parcasi oldugu icin bicimi sikidir.
  factory AppRelease.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    final build = json['buildNumber'];
    final sha256 = json['sha256'];
    final size = json['size'];
    if (version is! String ||
        !_version.hasMatch(version) ||
        build is! int ||
        build < 1 ||
        sha256 is! String ||
        !_sha256.hasMatch(sha256) ||
        size is! int ||
        size < 1 ||
        size > maxSize) {
      throw const UpdateException('Güncelleme bilgisi okunamadı.');
    }
    final notes = json['notes'];
    return AppRelease(
      version: version,
      buildNumber: build,
      sha256: sha256,
      size: size,
      notes: [
        if (notes is List)
          for (final note in notes.whereType<String>().take(_maxNotes))
            note.length > _maxNoteLength
                ? '${note.substring(0, _maxNoteLength)}…'
                : note,
      ],
    );
  }

  /// Flutter'in web derlemesine koydugu version.json.
  factory AppRelease.fromWebJson(Map<String, dynamic> json) {
    final version = json['version'];
    final build = int.tryParse('${json['build_number']}');
    if (version is! String || !_version.hasMatch(version) || build == null) {
      throw const UpdateException('Güncelleme bilgisi okunamadı.');
    }
    return AppRelease(version: version, buildNumber: build);
  }
}

/// Mesaj kullaniciya gosterilir.
class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Kullanici indirmeyi iptal etti.
class UpdateCancelled implements Exception {
  const UpdateCancelled();
}

/// Android, bu uygulamanin paket kurmasina henuz izin vermiyor.
class InstallPermissionRequired implements Exception {
  const InstallPermissionRequired();
}
