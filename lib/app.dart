import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/application/auth_controller.dart';
import 'features/auth/domain/auth_session.dart';
import 'features/customers/application/customer_providers.dart';
import 'features/orders/application/cart_controller.dart';

class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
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
        Future.microtask(() => _onUserChanged(next));
      },
      fireImmediately: true,
    );
  }

  /// Baska kullanici girince onceki kullanicinin sepeti ve musterisi
  /// kalmaz. Bayinin musterisi kendi kaydina sabitlenir.
  Future<void> _onUserChanged(AppUser? user) async {
    if (!mounted) return;
    ref.invalidate(cartProvider);
    ref.read(selectedCustomerProvider.notifier).state = null;

    final customerId = user?.role.isDealer == true ? user!.customerId : null;
    if (customerId == null) return;
    try {
      final customers =
          await ref.read(customerRepositoryProvider).getCustomers();
      if (!mounted || ref.read(currentUserProvider)?.id != user!.id) return;
      ref.read(selectedCustomerProvider.notifier).state =
          customers.where((c) => c.id == customerId).firstOrNull;
    } on Object {
      // Musteri listesi alinamazsa katalog genel fiyatla acilir.
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'Katalog ve Sipariş',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
      // Uygulama yalnizca Turkce: Material metinleri (geri, kopyala, tarih
      // secici vb.) ve sayi bicimleri tr_TR olur.
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
