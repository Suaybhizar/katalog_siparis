import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/admin/presentation/admin_home_screen.dart';
import '../../features/users/presentation/user_form_screen.dart';
import '../../features/users/presentation/user_list_screen.dart';
import '../../features/reports/presentation/customer_sales_screen.dart';
import '../../features/reports/presentation/order_summary_screen.dart';
import '../../features/reports/presentation/top_products_screen.dart';
import '../../features/customers/presentation/admin/customer_admin_list_screen.dart';
import '../../features/customers/presentation/admin/customer_form_screen.dart';
import '../../features/customers/presentation/admin/deleted_customers_screen.dart';
import '../../features/pricing/presentation/customer_prices_screen.dart';
import '../../features/pricing/presentation/price_list_form_screen.dart';
import '../../features/pricing/presentation/price_list_items_screen.dart';
import '../../features/pricing/presentation/price_list_list_screen.dart';
import '../../features/auth/application/auth_controller.dart';
import '../../features/app_update/presentation/app_update_screen.dart';
import '../../features/auth/presentation/change_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';

import '../../features/catalog/presentation/admin/brand_category_screen.dart';
import '../../features/catalog/presentation/admin/product_admin_list_screen.dart';
import '../../features/catalog/presentation/admin/product_form_screen.dart';
import '../../features/catalog/presentation/catalog_screen.dart';
import '../../features/catalog/presentation/product_detail_screen.dart';
import '../../features/catalog/presentation/scan/scan_screen.dart';
import '../../features/customers/presentation/customer_select_screen.dart';
import '../../features/customers/presentation/widgets/selected_customer_button.dart';
import '../../features/imports/presentation/import_detail_screen.dart';
import '../../features/imports/presentation/imports_screen.dart';
import '../../features/orders/presentation/cart_screen.dart';
import '../../features/orders/presentation/order_detail_screen.dart';
import '../../features/orders/presentation/orders_screen.dart';
import '../../features/orders/presentation/pending_orders_screen.dart';
import '../../features/orders/presentation/widgets/add_to_cart_button.dart';
import '../../features/orders/presentation/widgets/customer_price_text.dart';
import '../../features/orders/presentation/widgets/product_order_panel.dart';
import '../../features/orders/presentation/widgets/scan_add_panel.dart';
import 'account_menu.dart';
import 'app_shell.dart';
import 'auth_redirect.dart';

/// Rotalar:
///   /                      Katalog            (sekme 1)
///   /product/:barcode      Urun detayi
///   /cart                  Sepet              (sekme 2)
///   /orders                Siparisler         (sekme 3)
///   /orders/pending        Cihazda bekleyen siparisler (cevrimdisi)
///   /orders/:id            Siparis detayi
///   /scan                  Barkod okutma/girme (tam ekran, tum roller)
///   /customers             Musteri secimi (tam ekran, sekmelerin ustunde)
///   /admin                 Yonetim (sekme 4, admin; Personel yalnizca raporlar)
///   /admin/reports/order-summary  Siparis ozeti (admin, Personel)
///   /admin/reports/customer-sales Musteri satislari (admin, Personel)
///   /admin/reports/top-products   En cok satanlar (admin, Personel)
///   /admin/products[/new|/:id]  Urun yonetimi
///   /admin/catalog        Marka ve kategoriler
///   /admin/imports[/:id]  Excel aktarimi ve sonucu
///   /admin/users[/new|/:id]  Kullanici yonetimi
///   /admin/customers[/new|/deleted|/:id[/prices]]  Musteri yonetimi, ozel fiyatlar
///   /admin/price-lists[/new|/:id[/edit]]  Fiyat listeleri ve fiyatlari
///   /password              Kendi sifresini degistirme (tum roller)
///   /update                Uygulama guncelleme (giris gerekmez)
///   /login                 Giris
///   /splash                Acilista oturum okunurken
///
/// Koruma: giris yoksa /login; bayi sepete ve musteri secimine giremez
/// (auth_redirect.dart). Router oturum degisince yeniden degerlendirilir
/// ama yeniden olusturulmaz; gezinme gecmisi korunur.
///
/// Router ayni zamanda ozellikleri birbirine baglayan yerdir: katalog
/// ekranlari siparis ozelligini bilmez, yalnizca yuva (slot) sunar;
/// yuvalar burada siparis bilesenleriyle doldurulur. Boylece katalog tek
/// basina test edilebilir ve ozellikler arasinda dongusel bagimlilik olmaz.
///
/// Web'de her ekranin kendi adresi olur; adres cubuguna yazilan link dogru
/// ekrani acar.
final appRouterProvider = Provider<GoRouter>((ref) {
  final authChanges = ValueNotifier<int>(0);
  ref.listen(authControllerProvider, (_, __) => authChanges.value++);
  ref.onDispose(authChanges.dispose);

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: authChanges,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      return authRedirect(
        // Hata da dahil: acilis ekrani yeniden denetir.
        loading: !auth.hasValue,
        user: auth.valueOrNull?.user,
        uri: state.uri,
      );
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => Consumer(
                  builder: (context, ref, _) {
                    final role = ref.watch(currentUserProvider)?.role;
                    final canOrder = role?.canPlaceOrders ?? false;
                    return CatalogScreen(
                      actions: [
                        // Bayinin musterisi sabittir, degistiremez.
                        if (role?.canSelectCustomer ?? false)
                          const SelectedCustomerButton(),
                        const AccountMenuButton(),
                      ],
                      cardPriceBuilder: (product) =>
                          CustomerPriceText(product: product),
                      cardActionBuilder: canOrder
                          ? (product) =>
                              AddToCartButton(product: product, compact: true)
                          : null,
                    );
                  },
                ),
                routes: [
                  GoRoute(
                    path: 'product/:barcode',
                    builder: (context, state) => Consumer(
                      builder: (context, ref, _) {
                        final canOrder = ref
                                .watch(currentUserProvider)
                                ?.role
                                .canPlaceOrders ??
                            false;
                        return ProductDetailScreen(
                          barcode: state.pathParameters['barcode']!,
                          actionsBuilder: canOrder
                              ? (context, product) =>
                                  ProductOrderPanel(product: product)
                              : null,
                        );
                      },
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
                  // 'pending', ':id'den once tanimlanmali.
                  GoRoute(
                    path: 'pending',
                    builder: (context, state) => const PendingOrdersScreen(),
                  ),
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
          // Yonetim (admin; Personel yalnizca raporlar; koruma auth_redirect'te).
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin',
                builder: (context, state) => const AdminHomeScreen(),
                routes: [
                  GoRoute(
                    path: 'reports/order-summary',
                    builder: (context, state) => const OrderSummaryScreen(),
                  ),
                  GoRoute(
                    path: 'reports/customer-sales',
                    builder: (context, state) => const CustomerSalesScreen(),
                  ),
                  GoRoute(
                    path: 'reports/top-products',
                    builder: (context, state) => const TopProductsScreen(),
                  ),
                  GoRoute(
                    path: 'products',
                    builder: (context, state) => const ProductAdminListScreen(),
                    routes: [
                      // 'new', ':id'den once tanimlanmali.
                      GoRoute(
                        path: 'new',
                        builder: (context, state) => const ProductFormScreen(),
                      ),
                      GoRoute(
                        path: ':id',
                        builder: (context, state) => ProductFormScreen(
                          productId: _intParam(state, 'id'),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'catalog',
                    builder: (context, state) => const BrandCategoryScreen(),
                  ),
                  GoRoute(
                    path: 'imports',
                    builder: (context, state) => const ImportsScreen(),
                    routes: [
                      GoRoute(
                        path: ':id',
                        builder: (context, state) => ImportDetailScreen(
                          importId: _intParam(state, 'id'),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'users',
                    builder: (context, state) => const UserListScreen(),
                    routes: [
                      // 'new', ':id'den once tanimlanmali.
                      GoRoute(
                        path: 'new',
                        builder: (context, state) => const UserFormScreen(),
                      ),
                      GoRoute(
                        path: ':id',
                        builder: (context, state) => UserFormScreen(
                          userId: _intParam(state, 'id'),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'customers',
                    builder: (context, state) =>
                        const CustomerAdminListScreen(),
                    routes: [
                      // 'new', ':id'den once tanimlanmali.
                      GoRoute(
                        path: 'new',
                        builder: (context, state) => const CustomerFormScreen(),
                      ),
                      GoRoute(
                        path: 'deleted',
                        builder: (context, state) =>
                            const DeletedCustomersScreen(),
                      ),
                      GoRoute(
                        path: ':id',
                        builder: (context, state) => CustomerFormScreen(
                          customerId: state.pathParameters['id'],
                        ),
                        routes: [
                          // Form altta kalir; donunce degisiklikler durur.
                          GoRoute(
                            path: 'prices',
                            builder: (context, state) => CustomerPricesScreen(
                              customerId: state.pathParameters['id']!,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'price-lists',
                    builder: (context, state) => const PriceListListScreen(),
                    routes: [
                      // 'new', ':id'den once tanimlanmali.
                      GoRoute(
                        path: 'new',
                        builder: (context, state) =>
                            const PriceListFormScreen(),
                      ),
                      GoRoute(
                        path: ':id',
                        // Sayi olmayan kimlik: liste bulunamadi ekrani.
                        builder: (context, state) => PriceListItemsScreen(
                          priceListId: _intParam(state, 'id'),
                        ),
                        routes: [
                          GoRoute(
                            path: 'edit',
                            builder: (context, state) => PriceListFormScreen(
                              priceListId: _intParam(state, 'id'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/scan',
        builder: (context, state) => Consumer(
          builder: (context, ref, _) {
            final canOrder =
                ref.watch(currentUserProvider)?.role.canPlaceOrders ?? false;
            return ScanScreen(
              actions: [
                if (canOrder)
                  TextButton(
                    onPressed: () => context.go('/cart'),
                    child: const Text('Sepete git'),
                  ),
              ],
              priceBuilder: (product) => CustomerPriceText(product: product),
              actionBuilder: canOrder
                  ? (product, onDone) =>
                      ScanAddPanel(product: product, onDone: onDone)
                  : null,
            );
          },
        ),
      ),
      GoRoute(
        path: '/password',
        builder: (context, state) => const ChangePasswordScreen(),
      ),
      GoRoute(
        path: '/update',
        builder: (context, state) => const AppUpdateScreen(),
      ),
      GoRoute(
        path: '/customers',
        builder: (context, state) => const CustomerSelectScreen(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Yol parametresini sayiya cevirir; gecersizse 0 (sunucu 404 doner).
int _intParam(GoRouterState state, String name) =>
    int.tryParse(state.pathParameters[name] ?? '') ?? 0;
