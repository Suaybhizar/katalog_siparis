import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import 'app_database.dart';
import 'open_database_stub.dart'
    if (dart.library.io) 'open_database_native.dart';

/// Cihazdaki veritabani; web'de ve ornek veri modunda null (cevrimdisi
/// ozellikler kapali, uygulama yalnizca sunucuyla calisir).
/// Testlerde bellekteki bir veritabaniyla degistirilir.
final appDatabaseProvider = Provider<AppDatabase?>((ref) {
  if (kIsWeb ||
      Env.useFakeApi ||
      defaultTargetPlatform != TargetPlatform.android) {
    return null;
  }
  final database = AppDatabase(openAppDatabase());
  ref.onDispose(database.close);
  return database;
});
