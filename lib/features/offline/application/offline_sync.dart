import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/app_database_provider.dart';
import '../../../core/database/offline_fallback_provider.dart';
import '../../../core/network/api_client.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/auth_session.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../customers/application/customer_providers.dart';
import '../data/api_offline_customer_source.dart';
import '../data/catalog_download.dart';
import '../domain/offline_customer.dart';

final offlineCustomerSourceProvider = Provider<OfflineCustomerSource>(
    (ref) => ApiOfflineCustomerSource(ref.watch(dioProvider)));

final catalogDownloadProvider = Provider<CatalogDownload>((ref) {
  return CatalogDownload(
    products: ref.watch(remoteProductRepositoryProvider),
    customers: ref.watch(remoteCustomerRepositoryProvider),
    offlineCustomers: ref.watch(offlineCustomerSourceProvider),
  );
});

class OfflineSyncState {
  const OfflineSyncState({
    this.supported = false,
    this.syncedAt,
    this.running = false,
    this.error,
  });

  /// Cihazda cevrimdisi veri tutuluyor mu (Android ve gercek API)?
  final bool supported;

  /// Cihazdaki verinin tarihi; veri yoksa null.
  final DateTime? syncedAt;
  final bool running;

  /// Son indirme basarisizsa; eski veri kullanilmaya devam eder.
  final Object? error;
}

/// Cevrimdisi verinin yasami: giriste ve eskiyince indirilir, oturum
/// kapaninca silinir (D-050).
class OfflineSyncController extends Notifier<OfflineSyncState> {
  static const maxAge = Duration(hours: 1);

  /// Oturum degisince artar; onceki kullanicinin suren indirmesi yazilmaz.
  int _generation = 0;
  Future<void>? _running;

  AppDatabase? get _db => ref.read(appDatabaseProvider);
  DateTime get _now => ref.read(clockProvider)().toUtc();

  @override
  OfflineSyncState build() {
    final db = ref.watch(appDatabaseProvider);
    if (db == null) return const OfflineSyncState();
    ref.listen<AsyncValue<AuthSession?>>(authControllerProvider,
        (previous, next) {
      // Oturum okunurken "giris yok" sayilip veri silinmesin.
      if (!next.hasValue) return;
      final user = next.value?.user;
      if ((previous?.hasValue ?? false) &&
          previous!.value?.user.id == user?.id) {
        return;
      }
      unawaited(_onSession(user));
    }, fireImmediately: true);
    return const OfflineSyncState(supported: true);
  }

  Future<void> _onSession(AppUser? user) async {
    final generation = ++_generation;
    _running = null;
    // build() bitmeden durum degistirilemez.
    await Future<void>.value();
    final db = _db;
    if (db == null) return;
    final saved = await readOfflineSync(db);
    if (generation != _generation) return;
    if (saved?.userId == user?.id && user != null) {
      state = OfflineSyncState(supported: true, syncedAt: saved!.syncedAt);
    } else {
      await db.clearOfflineData();
      if (generation != _generation) return;
      state = const OfflineSyncState(supported: true);
    }
    if (user != null) await syncIfStale();
  }

  /// Veri [maxAge]'den eskiyse indirir (baglanti veya uygulama donunce).
  Future<void> syncIfStale() async {
    final at = state.syncedAt;
    if (at != null && _now.difference(at.toUtc()) < maxAge) return;
    await syncNow();
  }

  /// Hata firlatmaz; sonuc [state]'te.
  Future<void> syncNow() {
    if (_running case final running?) return running;
    final generation = _generation;
    final run = _sync(generation);
    _running = run;
    return run.whenComplete(() {
      if (identical(_running, run)) _running = null;
    });
  }

  Future<void> _sync(int generation) async {
    final db = _db;
    final user = ref.read(currentUserProvider);
    if (db == null || user == null) return;
    final previous = state.syncedAt;
    state =
        OfflineSyncState(supported: true, syncedAt: previous, running: true);
    try {
      final startedAt = _now;
      final snapshot = await ref.read(catalogDownloadProvider).fetch(user);
      if (generation != _generation) return;
      await writeSnapshot(db, snapshot, userId: user.id, syncedAt: startedAt);
      if (generation != _generation) return;
      state = OfflineSyncState(supported: true, syncedAt: startedAt);
    } catch (error) {
      if (generation != _generation) return;
      state =
          OfflineSyncState(supported: true, syncedAt: previous, error: error);
    }
  }
}

final offlineSyncProvider =
    NotifierProvider<OfflineSyncController, OfflineSyncState>(
        OfflineSyncController.new);
