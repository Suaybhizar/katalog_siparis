import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/app.dart';
import 'package:katalog_siparis/core/network/connection_status.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/catalog_search_field.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/product_card.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/offline/application/offline_sync.dart';
import 'package:katalog_siparis/features/orders/application/cart_controller.dart';
import 'package:katalog_siparis/features/orders/application/order_providers.dart';
import 'package:katalog_siparis/features/orders/application/pending_order_providers.dart';
import 'package:katalog_siparis/features/orders/data/fake_order_repository.dart';
import 'package:katalog_siparis/features/orders/domain/order.dart';
import 'package:katalog_siparis/features/orders/domain/order_line.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/auth_overrides.dart';
import '../../helpers/offline_overrides.dart';

const _cream = 'Nemlendirici Yüz Kremi 50 ml';
const _phone = Size(400, 860);

/// Sunucu siparisi kabul ettigi her seferde sayilir (baglanti yoksa sayilmaz).
class _CountingOrders extends FakeOrderRepository {
  _CountingOrders(this.network)
      : super(currentUser: () => demoUser(UserRole.dealer));

  final TestNetwork network;
  int submitted = 0;

  @override
  Future<Order> submitOrder({
    required String customerId,
    required String customerName,
    required List<OrderLine> lines,
    required String idempotencyKey,
    String? note,
    int? expectedTotalKurus,
  }) async {
    await network.probe();
    submitted++;
    return super.submitOrder(
      customerId: customerId,
      customerName: customerName,
      lines: lines,
      idempotencyKey: idempotencyKey,
      note: note,
      expectedTotalKurus: expectedTotalKurus,
    );
  }
}

Finder _addButtonOf(String productName) => find.descendant(
      of: find.widgetWithText(ProductCard, productName),
      matching: find.byIcon(Icons.add_shopping_cart_rounded),
    );

/// Gercek zamanli isleri (veritabani) bekler; her turda ekrani surer.
Future<void> until(
  WidgetTester tester,
  bool Function() done,
  String what,
) async {
  for (var i = 0; i < 500 && !done(); i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(done(), isTrue, reason: what);
}

/// Animasyonlar (snackbar, sayfa geçişi) bitene kadar birkaç kare süre.
/// pumpAndSettle kullanılmaz: ekrandaki yükleme göstergeleri hiç durmaz.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

bool shown(Finder finder) => finder.evaluate().isNotEmpty;

void main() {
  testWidgets(
      'bayi internetsizken siparişi kuyruğa alır; bağlantı gelince bir kez gider',
      (tester) async {
    tester.view.physicalSize = _phone;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final db = memoryDatabase();
    final network = TestNetwork();
    final orders = _CountingOrders(network);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...signedInAs(UserRole.dealer),
        ...offlineOverrides(
          db,
          network,
          RepositoryOfflineCustomerSource(FakeProductRepository(), [
            for (final c in FakeCustomerRepository.sampleCustomers) c.customer,
          ]),
        ),
        orderRepositoryProvider.overrideWithValue(orders),
      ],
      child: const App(),
    ));
    final container =
        ProviderScope.containerOf(tester.element(find.byType(App)));

    // 1. Giriste katalog ve fiyatlar cihaza iner.
    await until(
        tester,
        () => container.read(offlineSyncProvider).syncedAt != null,
        'katalog cihaza inmedi');
    await settle(tester);

    // 2. Internet kesilir.
    network.online = false;
    await tester
        .runAsync(() => container.read(connectionProvider.notifier).check());
    await settle(tester);
    expect(find.textContaining('Çevrimdışı · fiyatlar'), findsOneWidget);

    // 3. Cihazdaki katalogdan ürün sepete eklenir.
    await tester.enterText(find.byType(TextField).first, 'nemlendirici');
    await tester.pump(CatalogSearchField.debounce);
    await until(tester, () => shown(find.widgetWithText(ProductCard, _cream)),
        'cihazda ürün bulunamadı');
    await tester.tap(_addButtonOf(_cream));
    await settle(tester);

    await tester.tap(find.text('Sepet'));
    await settle(tester);
    await until(tester, () => shown(find.text('Siparişi gönder')),
        'sepette sipariş düğmesi yok');
    expect(find.text('1 ürün · 1 adet'), findsOneWidget);

    // 4. Siparis gonderilir: kuyruga alinir, bekleyenler ekranina gidilir.
    await tester.ensureVisible(find.text('Siparişi gönder'));
    await tester.tap(find.text('Siparişi gönder'));
    await until(tester, () => shown(find.text('Bekleyen siparişler')),
        'bekleyen siparişler ekranı açılmadı');
    await settle(tester);

    expect(
      find.textContaining('Bağlantı yok. Sipariş cihazda saklandı'),
      findsOneWidget,
    );
    expect(find.text('Bağlantı gelince gönderilecek.'), findsOneWidget);
    expect(container.read(cartQuantityProvider), 0);
    expect(orders.submitted, 0);

    // 5. Internet geri gelir; "Yeniden dene" bağlantıyı yoklar.
    network.online = true;
    await tester.tap(find.text('Yeniden dene'));
    await until(tester, () => shown(find.text('Bekleyen 1 sipariş gönderildi')),
        'gönderim bildirimi çıkmadı');
    await settle(tester);

    expect(orders.submitted, 1);
    expect(find.text('Bekleyen sipariş yok'), findsOneWidget);
    expect(find.text('Yeniden dene'), findsNothing);

    final left = await tester.runAsync(() => container
        .read(pendingOrderStoreProvider)!
        .list(container.read(currentUserProvider)!.id));
    expect(left, isEmpty);
    expect(tester.takeException(), isNull);

    await tester.runAsync(db.close);
  });
}
