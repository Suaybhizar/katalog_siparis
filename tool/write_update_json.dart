// Yayinlanan APK icin update.json uretir (CI'daki yayin isi calistirir).
//
//   dart run tool/write_update_json.dart <apk> <cikti-klasoru>
//
// Cikti: update.json (uygulamanin okudugu) ve notlar.md (Release aciklamasi).
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// Surumun CHANGELOG bolumu; yoksa hata.
String changelogSection(String changelog, String version) {
  final text = changelog.replaceAll('\r\n', '\n');
  final heading =
      RegExp('^## \\[${RegExp.escape(version)}\\].*\$', multiLine: true);
  final match = heading.firstMatch(text);
  if (match == null) {
    throw FormatException('CHANGELOG: "## [$version]" bolumu yok.');
  }
  final next = text.indexOf('\n## [', match.end);
  return text.substring(match.end, next < 0 ? null : next).trim();
}

/// Uygulamada gosterilen duz satirlar: yalnizca maddeler, isaretler olmadan.
List<String> plainNotes(String section) => [
      for (final line in section.split('\n'))
        if (line.startsWith('- '))
          line
              .substring(2)
              .replaceAllMapped(
                  RegExp(r'\[([^\]]+)\]\([^)]*\)'), (m) => m.group(1)!)
              .replaceAll(RegExp('[*`]'), '')
              .trim(),
    ];

/// pubspec.yaml'daki surum ve build numarasi.
(String, int) pubspecVersion(String pubspec) {
  final match =
      RegExp(r'^version: (\d+\.\d+\.\d+)\+(\d+)[ \t\r]*$', multiLine: true)
          .firstMatch(pubspec);
  if (match == null) {
    throw const FormatException('pubspec.yaml: "version: x.y.z+n" yok.');
  }
  return (match.group(1)!, int.parse(match.group(2)!));
}

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
        'Kullanim: dart run tool/write_update_json.dart <apk> <cikti-klasoru>');
    exit(2);
  }
  final apk = File(args[0]);
  final (version, build) =
      pubspecVersion(File('pubspec.yaml').readAsStringSync());
  final section =
      changelogSection(File('CHANGELOG.md').readAsStringSync(), version);
  final manifest = {
    'version': version,
    'buildNumber': build,
    'sha256': '${await sha256.bind(apk.openRead()).first}',
    'size': apk.lengthSync(),
    'notes': plainNotes(section),
  };
  File('${args[1]}/update.json').writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(manifest)}\n');
  File('${args[1]}/notlar.md').writeAsStringSync('$section\n');
  stdout.writeln('update.json: $version+$build, ${manifest['size']} bayt');
}
