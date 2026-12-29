import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/application/auth_controller.dart';
import '../../features/orders/application/cart_controller.dart';
import '../../features/offline/presentation/offline_banner.dart';
import '../../features/orders/application/order_providers.dart';
import '../../features/orders/application/pending_order_providers.dart';
import '../../features/reports/application/report_providers.dart';
import '../formatting/count_format.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Uygulama kabugu: Katalog, Sepet, Siparisler ve Yonetim sekmeleri.
/// Sepet sekmesini siparis verebilen roller (bayi dahil, D-044), Yonetim
/// sekmesini admin ve Personel gorur (Personel yalnizca raporlari).
///
/// - Telefon (< 600 px): alt menu (NavigationBar).
/// - Tablet ve web (>= 600 px): sol yan menu (NavigationRail); genis
///   ekranda alt menu parmaga uzak ve yatay alani bosa harcar.
///
/// StatefulShellRoute her sekmenin gezinme gecmisini ayri tutar: sepete
/// gidip donunce katalogdaki kaydirma konumu ve acik urun detayi kaybolmaz.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onSelect(int index) {
    // Acik sekmeye tekrar dokunmak o sekmenin baslangicina doner.
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartQuantity = ref.watch(cartQuantityProvider);
    Widget cartIcon(IconData icon) => Badge(
          isLabelVisible: cartQuantity > 0,
          label: Text(formatBadgeCount(cartQuantity)),
          backgroundColor: AppColors.clay,
          child: Icon(icon),
        );

    // Karar bekleyen (fiyati degisen veya reddedilen) siparisler.
    final pendingActions = ref.watch(pendingActionCountProvider);
    Widget ordersIcon(IconData icon) => Badge(
          isLabelVisible: pendingActions > 0,
          label: Text(formatBadgeCount(pendingActions)),
          child: Icon(icon),
        );
    ref.listen(pendingOrderSenderProvider.select((s) => s.sentCount),
        (previous, next) {
      final sent = next - (previous ?? 0);
      if (sent <= 0) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bekleyen $sent sipariş gönderildi')));
    });

    final role = ref.watch(currentUserProvider)?.role;
    final canOrder = role?.canPlaceOrders ?? false;
    final showAdmin =
        (role?.isAdmin ?? false) || (role?.canViewReports ?? false);
    final destinations = [
      (
        branch: 0,
        icon: const Icon(Icons.grid_view_outlined),
        selected: const Icon(Icons.grid_view_rounded),
        label: 'Katalog',
      ),
      if (canOrder)
        (
          branch: 1,
          icon: cartIcon(Icons.shopping_bag_outlined),
          selected: cartIcon(Icons.shopping_bag_rounded),
          label: 'Sepet',
        ),
      (
        branch: 2,
        icon: ordersIcon(Icons.receipt_long_outlined),
        selected: ordersIcon(Icons.receipt_long_rounded),
        label: 'Siparişler',
      ),
      if (showAdmin)
        (
          branch: 3,
          icon: const Icon(Icons.admin_panel_settings_outlined),
          selected: const Icon(Icons.admin_panel_settings_rounded),
          label: 'Yönetim',
        ),
    ];

    final selected = destinations
        .indexWhere((d) => d.branch == navigationShell.currentIndex);
    final selectedIndex = selected < 0 ? 0 : selected;
    void onSelect(int index) {
      final branch = destinations[index].branch;
      // Baska kullanicilarin yeni siparisleri gorunsun; eski liste yenisi
      // gelene kadar ekranda kalir.
      if (branch == 2) ref.invalidate(ordersProvider);
      // Acik kalan rapor ekrani eski (or. iptalden onceki) veriyi gostermesin.
      if (branch == 3) {
        ref.invalidate(orderSummaryProvider);
        ref.invalidate(customerSalesProvider);
        ref.invalidate(topProductsProvider);
      }
      _onSelect(branch);
    }

    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.medium;
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              backgroundColor: AppColors.surface,
              indicatorColor: AppColors.plumSoft,
              selectedIconTheme: const IconThemeData(color: AppColors.plum),
              unselectedIconTheme:
                  const IconThemeData(color: AppColors.inkMuted),
              selectedIndex: selectedIndex,
              onDestinationSelected: onSelect,
              labelType: NavigationRailLabelType.all,
              groupAlignment: -0.9,
              destinations: [
                for (final d in destinations)
                  NavigationRailDestination(
                    icon: d.icon,
                    selectedIcon: d.selected,
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(
              width: 1,
              thickness: 1,
              color: AppColors.line,
            ),
            Expanded(child: OfflineBannerHost(child: navigationShell)),
          ],
        ),
      );
    }

    return Scaffold(
      body: OfflineBannerHost(child: navigationShell),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: NavigationBar(
          backgroundColor: AppColors.surface,
          indicatorColor: AppColors.plumSoft,
          surfaceTintColor: Colors.transparent,
          selectedIndex: selectedIndex,
          onDestinationSelected: onSelect,
          destinations: [
            for (final d in destinations)
              NavigationDestination(
                icon: d.icon,
                selectedIcon: d.selected,
                label: d.label,
              ),
          ],
        ),
      ),
    );
  }
}
