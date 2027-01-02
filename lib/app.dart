import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/database/app_database_provider.dart';
import 'core/network/connection_status.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/sample_data_banner.dart';
import 'features/auth/application/auth_controller.dart';
import 'features/auth/domain/auth_session.dart';
import 'features/catalog/application/catalog_providers.dart';
import 'features/customers/application/customer_providers.dart';
import 'features/offline/application/offline_sync.dart';
import 'features/orders/application/cart_controller.dart';
import 'features/orders/application/pending_order_providers.dart';

class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    // Ozellikler birbirini bilmez (D-010); oturum ile sepet/musteri
    // arasindaki bag burada, uygulamanin kokunde kurulur.
    ref.listenManual<AppUser?>(
      currentUserProvider,
      (previous, next) {
        if (previous?.id == next?.id) return;
        // Widget agaci kurulurken saglayici degistirilemez; bir sonraki
        // mikro gorevde yapilir.
        Future.microtask(() => _onUserChanged());
      },
      fireImmediately: true,
    );
    _connectOffline();
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  /// Cevrimdisi veri ve siparis kuyrugu (yalnizca Android, D-050, D-051):
  /// baglanti veya uygulama geri gelince guncellenir ve gonderilir.
  void _connectOffline() {
    if (ref.read(appDatabaseProvider) == null) return;
    // Dinlenmezse esitleme hic baslamaz.
    ref.listenManual(offlineSyncProvider, (_, __) {}, fireImmediately: true);
    ref.listenManual(connectionProvider, (_, online) {
      if (online) _onConnected();
    });
    _lifecycle = AppLifecycleListener(onResume: () async {
      await ref.read(connectionProvider.notifier).check();
      if (mounted && ref.read(connectionProvider)) await _onConnected();
    });
  }

  Future<void> _onConnected() async {
    if (ref.read(currentUserProvider) == null) return;
    // Kuyruk once: bekleyen siparis indirmeyi beklemesin.
    await ref.read(pendingOrderSenderProvider.notifier).flush();
    if (!mounted) return;
    if (ref.read(ownCustomerProvider).hasError) {
      await ref.read(ownCustomerProvider.notifier).load();
    }
    if (mounted) await ref.read(offlineSyncProvider.notifier).syncIfStale();
  }

  /// Baska kullanici girince onceki kullanicinin sepeti ve musterisi
  /// kalmaz. Bayinin musterisi kendi kaydina sabitlenir.
  Future<void> _onUserChanged() async {
    if (!mounted) return;
    ref.invalidate(cartProvider);
    ref.read(selectedCustomerProvider.notifier).state = null;
    // Aramada musteri adi veya vergi no kalabilir; sonraki kullanici gormesin.
    clearCatalogFilters(ref);
    ref.invalidate(customerSearchQueryProvider);

    await ref.read(ownCustomerProvider.notifier).load();
    if (!mounted || ref.read(currentUserProvider) == null) return;
    await ref.read(pendingOrderSenderProvider.notifier).flush();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'Katalog ve Sipariş',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
      builder: (context, child) => SampleDataBanner(child: child!),
      // Uygulama yalnizca Turkce: Material metinleri (geri, kopyala, tarih
      // secici vb.) ve sayi bicimleri tr_TR olur.
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
