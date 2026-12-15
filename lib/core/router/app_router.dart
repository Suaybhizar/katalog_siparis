import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/catalog/presentation/catalog_screen.dart';
import '../../features/catalog/presentation/product_detail_screen.dart';
import '../../features/customers/presentation/customer_select_screen.dart';
import '../../features/customers/presentation/widgets/selected_customer_button.dart';
import '../../features/orders/presentation/cart_screen.dart';
import '../../features/orders/presentation/order_detail_screen.dart';
import '../../features/orders/presentation/orders_screen.dart';
import '../../features/orders/presentation/widgets/add_to_cart_button.dart';
import '../../features/orders/presentation/widgets/customer_price_text.dart';
import '../../features/orders/presentation/widgets/product_order_panel.dart';
import 'app_shell.dart';

/// Rotalar:
///   /                      Katalog            (sekme 1)
///   /product/:barcode      Urun detayi
///   /cart                  Sepet              (sekme 2)
///   /orders                Siparisler         (sekme 3)
///   /orders/:id            Siparis detayi
///   /customers             Musteri secimi (tam ekran, sekmelerin ustunde)
///
/// Router ayni zamanda ozellikleri birbirine baglayan yerdir: katalog
/// ekranlari siparis ozelligini bilmez, yalnizca yuva (slot) sunar;
/// yuvalar burada siparis bilesenleriyle doldurulur. Boylece katalog tek
/// basina test edilebilir ve ozellikler arasinda dongusel bagimlilik olmaz.
///
/// Web'de her ekranin kendi adresi olur; adres cubuguna yazilan link dogru
/// ekrani acar.
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => CatalogScreen(
                  actions: const [SelectedCustomerButton()],
                  cardPriceBuilder: (product) =>
                      CustomerPriceText(product: product),
                  cardActionBuilder: (product) =>
                      AddToCartButton(product: product, compact: true),
                ),
                routes: [
                  GoRoute(
                    path: 'product/:barcode',
                    builder: (context, state) => ProductDetailScreen(
                      barcode: state.pathParameters['barcode']!,
                      actionsBuilder: (context, product) =>
                          ProductOrderPanel(product: product),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/cart',
                builder: (context, state) => const CartScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/orders',
                builder: (context, state) => const OrdersScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => OrderDetailScreen(
                      orderId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/customers',
        builder: (context, state) => const CustomerSelectScreen(),
      ),
    ],
  );
});
