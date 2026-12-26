import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _channel = MethodChannel('katalog_siparis/app_settings');

/// Telefonun ayarlarinda bu uygulamanin sayfasini acar (kalici reddedilen
/// izin yalnizca oradan verilir). Karsiligi MainActivity.kt'de; ek paket
/// gerekmez. Testlerde override edilir.
final openAppSettingsProvider = Provider<Future<void> Function()>((ref) {
  return () async {
    try {
      await _channel.invokeMethod<void>('open');
    } on PlatformException {
      // Ayar sayfasi yoksa ekrandaki aciklama yeterli.
    } on MissingPluginException {
      // Android disinda karsiligi yok.
    }
  };
});
