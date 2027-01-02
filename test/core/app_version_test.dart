import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/config/app_version.dart';

void main() {
  test('uygulamadaki surum pubspec.yaml ile ayni', () {
    final version = RegExp(r'^version: (\S+)', multiLine: true)
        .firstMatch(File('pubspec.yaml').readAsStringSync())!
        .group(1);
    expect('$appVersionName+$appBuildNumber', version);
  });
}
