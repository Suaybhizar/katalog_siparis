import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/application/auth_controller.dart';
import '../network/connection_status.dart';
import '../network/offline_fallback.dart';
import 'app_database.dart';
import 'app_database_provider.dart';

/// Indirilmis verinin sahibi ve tarihi; veri yoksa null.
Future<OfflineSyncRow?> readOfflineSync(AppDatabase db) =>
    db.select(db.offlineSync).getSingleOrNull();

/// Yerel veri yalnizca onu indiren kullaniciya gosterilir.
final offlineFallbackProvider = Provider<OfflineFallback?>((ref) {
  final db = ref.watch(appDatabaseProvider);
  if (db == null) return null;
  return OfflineFallback(
    isOnline: () => ref.read(connectionProvider),
    hasLocalData: () async {
      final userId = ref.read(currentUserProvider)?.id;
      final sync = await readOfflineSync(db);
      return userId != null && sync?.userId == userId;
    },
  );
});
