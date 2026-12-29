import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/env.dart';

void main() {
  ensureSafeConfig(
    releaseMode: kReleaseMode,
    useFakeApi: Env.useFakeApi,
    hasApiBaseUrl: Env.hasApiBaseUrl,
    apiBaseUrl: Env.apiBaseUrl,
  );
  _registerFontLicenses();
  runApp(const ProviderScope(child: App()));
}

/// Gomulu fontlarin lisanslarini Flutter'in "Lisanslar" sayfasina ekler.
void _registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (package, file) in const [
      ('DM Serif Display', 'assets/fonts/OFL-dmserifdisplay.txt'),
      ('IBM Plex', 'assets/fonts/OFL-ibmplex.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks(
          [package], await rootBundle.loadString(file));
    }
  });
}
