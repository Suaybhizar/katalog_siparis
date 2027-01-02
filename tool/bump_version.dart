// Surumu artirir: pubspec.yaml, lib/core/config/app_version.dart, CHANGELOG.md.
//
//   dart run tool/bump_version.dart 0.13.0
//
// Build numarasi bir artar. CHANGELOG'daki "Yayimlanmadi" bolumu yeni surumun
// basligini alir; uygulamadaki "Yenilikler" listesi oradan uretilir.
import 'dart:io';

final _version = RegExp(r'^\d{1,4}\.\d{1,4}\.\d{1,4}$');
final _pubspecLine =
    RegExp(r'^version: (\d+)\.(\d+)\.(\d+)\+(\d+)[ \t]*$', multiLine: true);

/// Yeni pubspec icerigi ve build numarasi.
(String, int) bumpPubspec(String pubspec, String version) {
  if (!_version.hasMatch(version)) {
    throw FormatException('Surum x.y.z biciminde olmali: $version');
  }
  final match = _pubspecLine.firstMatch(pubspec);
  if (match == null) {
    throw const FormatException('pubspec.yaml: "version: x.y.z+n" yok.');
  }
  final old = [for (var i = 1; i <= 3; i++) int.parse(match.group(i)!)];
  final next = [for (final part in version.split('.')) int.parse(part)];
  final diff = [for (var i = 0; i < 3; i++) next[i].compareTo(old[i])]
      .firstWhere((c) => c != 0, orElse: () => 0);
  if (diff <= 0) {
    throw FormatException('$version, ${old.join('.')} surumunden buyuk degil.');
  }
  final build = int.parse(match.group(4)!) + 1;
  return (
    pubspec.replaceRange(match.start, match.end, 'version: $version+$build'),
    build,
  );
}

String bumpAppVersion(String source, String version, int build) => source
    .replaceFirst(
        RegExp(r"appVersionName = '[^']*'"), "appVersionName = '$version'")
    .replaceFirst(RegExp(r'appBuildNumber = \d+'), 'appBuildNumber = $build');

/// [day]: yyyy-MM-dd. Yayimlanmamis degisiklik yoksa hata verir.
String bumpChangelog(String changelog, String version, String day) {
  const heading = '## [Yayımlanmadı]';
  final start = changelog.indexOf(heading);
  if (start < 0) throw const FormatException('CHANGELOG: "$heading" yok.');
  final bodyStart = start + heading.length;
  final next = changelog.indexOf('\n## [', bodyStart);
  final body = changelog.substring(bodyStart, next < 0 ? null : next);
  if (!body.contains('\n- ')) {
    throw const FormatException('CHANGELOG: yayimlanmamis degisiklik yok.');
  }
  return changelog.replaceRange(
      bodyStart, bodyStart, '\n\n## [$version] - $day');
}

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('Kullanim: dart run tool/bump_version.dart <x.y.z>');
    exit(2);
  }
  final version = args.single;
  final pubspec = File('pubspec.yaml');
  final appVersion = File('lib/core/config/app_version.dart');
  final changelog = File('CHANGELOG.md');
  try {
    // Once hepsi hesaplanir: hata olursa hicbir dosya degismez.
    final (newPubspec, build) =
        bumpPubspec(pubspec.readAsStringSync(), version);
    final newAppVersion =
        bumpAppVersion(appVersion.readAsStringSync(), version, build);
    final newChangelog = bumpChangelog(changelog.readAsStringSync(), version,
        DateTime.now().toIso8601String().substring(0, 10));
    pubspec.writeAsStringSync(newPubspec);
    appVersion.writeAsStringSync(newAppVersion);
    changelog.writeAsStringSync(newChangelog);
    stdout.writeln('Surum: $version+$build');
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exit(1);
  }
}
