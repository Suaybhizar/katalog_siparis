import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/config/app_version.dart';

import '../../tool/bump_version.dart';
import '../../tool/write_update_json.dart';

const _changelog = '''
# Değişiklikler

## [Yayımlanmadı]

### Eklendi
- **Yeni** ekran, bkz. [kılavuz](docs/x.md)
- `kod` düzeltmesi

## [0.11.0] - 2027-01-01

- Eski madde
''';

void main() {
  test('surum ve build numarasi birlikte artar', () {
    final (pubspec, build) =
        bumpPubspec('name: x\nversion: 0.11.0+2\n\nenvironment:\n', '0.12.0');
    expect(pubspec, 'name: x\nversion: 0.12.0+3\n\nenvironment:\n');
    expect(build, 3);
    expect(
        bumpAppVersion(
            "const appVersionName = '0.11.0';\nconst appBuildNumber = 2;\n",
            '0.12.0',
            3),
        "const appVersionName = '0.12.0';\nconst appBuildNumber = 3;\n");
  });

  test('kucuk, ayni veya bicimsiz surum reddedilir', () {
    for (final version in ['0.11.0', '0.10.9', '0.12', 'v0.12.0', '1.0.0+5']) {
      expect(() => bumpPubspec('version: 0.11.0+2', version),
          throwsFormatException,
          reason: version);
    }
    expect(bumpPubspec('version: 0.9.0+2', '0.10.0').$2, 3);
  });

  test('CHANGELOG basligi eklenir, notlar duz metne cevrilir', () {
    final changelog = bumpChangelog(_changelog, '0.12.0', '2027-01-02');
    expect(
        changelog,
        contains(
            '## [Yayımlanmadı]\n\n## [0.12.0] - 2027-01-02\n\n### Eklendi'));

    final section = changelogSection(changelog, '0.12.0');
    expect(section, isNot(contains('Eski madde')));
    expect(plainNotes(section), ['Yeni ekran, bkz. kılavuz', 'kod düzeltmesi']);

    expect(() => bumpChangelog(changelog, '0.13.0', '2027-01-03'),
        throwsFormatException);
    expect(() => changelogSection(changelog, '9.9.9'), throwsFormatException);
  });

  test('bu surumun notlari yayina hazir', () {
    final section = changelogSection(
        File('CHANGELOG.md').readAsStringSync(), appVersionName);
    expect(plainNotes(section), isNotEmpty);
  });
}
