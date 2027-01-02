import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/database/app_database.dart';
import 'package:katalog_siparis/core/network/connection_status.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/domain/auth_session.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/domain/product_query.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/customers/domain/customer_query.dart';
import 'package:katalog_siparis/features/orders/application/cart_controller.dart';
import 'package:katalog_siparis/features/orders/application/order_providers.dart';
import 'package:katalog_siparis/features/orders/application/pending_order_providers.dart';
import 'package:katalog_siparis/features/orders/data/fake_order_repository.dart';
import 'package:katalog_siparis/features/orders/domain/order.dart';
import 'package:katalog_siparis/features/orders/domain/order_line.dart';
import 'package:katalog_siparis/features/orders/domain/pending_order.dart';
import 'package:katalog_siparis/features/orders/domain/price_changed_exception.dart';

import '../../helpers/auth_overrides.dart';
import '../../helpers/offline_overrides.dart';

/// Sunucu: istege gore yaniti kaybeder veya hata doner.
class _Orders extends FakeOrderRepository {
  _Orders(this.network, AppUser user) : super(currentUser: () => user);

  final TestNetwork network;

  /// Siparis acilir ama yanit telefona ulasmaz.
  bool loseResponse = false;
  Object? failure;
  final keys = <String>[];
  final expected = <int?>[];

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
    keys.add(idempotencyKey);
    expected.add(expectedTotalKurus);
    if (failure case final f?) throw f;
    final order = await super.submitOrder(
      customerId: customerId,
      customerName: customerName,
      lines: lines,
      idempotencyKey: idempotencyKey,
      note: note,
    );
    if (loseResponse) throw timeoutError();
    return order;
  }
}

void main() {
  late AppDatabase db;
  late TestNetwork network;
  late _Orders server;

  setUp(() {
    db = memoryDatabase();
    network = TestNetwork();
  });
  tearDown(() => db.close());

  Future<ProviderContainer> start(UserRole role, {_Orders? orders}) async {
    server = orders ?? _Orders(network, demoUser(role));
    final container = ProviderContainer(overrides: [
      ...signedInAs(role),
      ...offlineOverrides(db, network,
          RepositoryOfflineCustomerSource(FakeProductRepository(), [])),
      orderRepositoryProvider.overrideWithValue(server),
      productRepositoryProvider.overrideWithValue(FakeProductRepository()),
      customerRepositoryProvider.overrideWithValue(FakeCustomerRepository()),
    ]);
    addTearDown(container.dispose);
    await container.read(authControllerProvider.future);
    container.listen(orderSubmitProvider, (_, __) {});
    return container;
  }

  Future<void> fillCart(ProviderContainer container) async {
    final customers =
        await FakeCustomerRepository().getCustomers(const CustomerQuery());
    container.read(selectedCustomerProvider.notifier).state =
        customers.items.firstWhere((c) => c.id == 'C001');
    final products =
        (await FakeProductRepository().getProducts(const ProductQuery())).items;
    container.read(cartProvider.notifier)
      ..add(products[0], quantity: 3)
      ..add(products[1]);
    await container.read(cartProvider.notifier).pricesSettled;
  }

  Future<List<PendingOrder>> pending(ProviderContainer container) => container
      .read(pendingOrderStoreProvider)!
      .list(container.read(currentUserProvider)!.id);

  Future<int> serverOrders() async => (await server.getOrders()).totalCount;

  /// Baglanti yokken bir siparis kuyruga alinmis container.
  Future<ProviderContainer> withQueued() async {
    final container = await start(UserRole.dealer);
    await fillCart(container);
    network.online = false;
    await container.read(connectionProvider.notifier).check();
    await container.read(orderSubmitProvider.notifier).submit(note: 'acele');
    return container;
  }

  Future<void> reconnectAndFlush(ProviderContainer container) async {
    network.online = true;
    await container.read(pendingOrderSenderProvider.notifier).flush();
  }

  test('baglanti yokken kuyruga alinir, sepet bosalir', () async {
    final container = await withQueued();
    expect(container.read(orderSubmitProvider.notifier).queued, isTrue);
    expect(container.read(orderSubmitProvider).hasError, isFalse);
    expect(container.read(cartProvider).isEmpty, isTrue);

    final order = (await pending(container)).single;
    expect(order.note, 'acele');
    expect(order.lines.map((l) => l.quantity), [3, 1]);
    expect(order.expectedTotalKurus, OrderTotals.of(order.lines).grossKurus);
    expect(order.canDelete, isTrue);
    expect(await serverOrders(), 0);
  });

  test('uygulama yeniden acilinca durur; baglanti gelince bir kez gider',
      () async {
    (await withQueued()).dispose();
    final container = await start(UserRole.dealer);
    expect(await pending(container), hasLength(1));

    // Baglanti yokken deneme siparisi "ulasmis olabilir" yapmaz.
    await container.read(pendingOrderSenderProvider.notifier).flush();
    expect((await pending(container)).single.canDelete, isTrue);

    network.online = true;
    final sender = container.read(pendingOrderSenderProvider.notifier);
    await Future.wait([sender.flush(), sender.flush()]);
    await sender.flush();
    expect(await pending(container), isEmpty);
    expect(await serverOrders(), 1);
    expect(server.keys, hasLength(1));
    expect(server.expected.single, isNotNull);
    expect(container.read(pendingOrderSenderProvider).sentCount, 1);
  });

  test('yanit kaybolursa ayni anahtarla tekrar: tek siparis', () async {
    final container = await start(UserRole.dealer);
    await fillCart(container);
    server.loseResponse = true;
    await container.read(orderSubmitProvider.notifier).submit();

    final order = (await pending(container)).single;
    expect(order.maybeSent, isTrue);
    // Sunucuda acilmis olabilir: silinemez.
    await container.read(pendingOrderSenderProvider.notifier).delete(order);
    expect(await pending(container), hasLength(1));

    server.loseResponse = false;
    await reconnectAndFlush(container);
    expect(await pending(container), isEmpty);
    expect(await serverOrders(), 1);
    expect(server.keys.toSet(), hasLength(1));
  });

  test('fiyat degisince sorulur; onaylaninca yeni toplamla gider', () async {
    final container = await withQueued();
    server.failure = const PriceChangedException(99900);
    await reconnectAndFlush(container);

    var order = (await pending(container)).single;
    expect(order.status, PendingOrderStatus.priceChanged);
    expect(order.serverTotalKurus, 99900);
    expect(order.canDelete, isTrue);

    // Onaysiz gonderilmez.
    server.failure = null;
    await reconnectAndFlush(container);
    expect(await serverOrders(), 0);

    order = (await pending(container)).single;
    await container
        .read(pendingOrderSenderProvider.notifier)
        .approveNewTotal(order);
    expect(server.expected.last, 99900);
    expect(await pending(container), isEmpty);
    expect(await serverOrders(), 1);
  });

  for (final status in [400, 403, 404, 409]) {
    test('$status: gonderilemedi, sunucunun mesaji saklanir', () async {
      final container = await withQueued();
      server.failure = serverError(status, 'Ürün satışta değil.');
      await reconnectAndFlush(container);
      final order = (await pending(container)).single;
      expect(order.status, PendingOrderStatus.rejected);
      expect(order.message, 'Ürün satışta değil.');
      expect(order.canDelete, isTrue);
    });
  }

  for (final (status, canDelete) in [
    (401, true),
    (429, true),
    (500, false),
    (503, false),
  ]) {
    test('$status: bekler', () async {
      final container = await withQueued();
      server.failure = serverError(status);
      await reconnectAndFlush(container);
      final order = (await pending(container)).single;
      expect(order.status, PendingOrderStatus.waiting);
      expect(order.canDelete, canDelete);
    });
  }

  test('reddedilen siparis sepete alinir', () async {
    final container = await withQueued();
    server.failure = serverError(400, 'x');
    await reconnectAndFlush(container);
    final order = (await pending(container)).single;
    final missing = await container
        .read(pendingOrderSenderProvider.notifier)
        .moveToCart(order);
    expect(missing, isEmpty);
    expect(container.read(cartNoteProvider), 'acele');
    expect(container.read(cartQuantityProvider), 4);
    expect(container.read(selectedCustomerProvider)?.id, 'C001');
    expect(await pending(container), isEmpty);
  });

  test('baska kullanicinin oturumunda gorunmez ve gonderilmez', () async {
    (await withQueued()).dispose();
    network.online = true;
    final other = await start(UserRole.salesRep);
    expect(await pending(other), isEmpty);
    await other.read(pendingOrderSenderProvider.notifier).flush();
    expect(server.keys, isEmpty);

    // Sahibi donunce gider.
    final owner = await start(UserRole.dealer);
    await owner.read(pendingOrderSenderProvider.notifier).flush();
    expect(await serverOrders(), 1);
  });

  for (final role in [UserRole.admin, UserRole.staff]) {
    test('${role.name}: kuyruga alinmaz, hata gosterilir, sepet kalir',
        () async {
      final container = await start(role);
      await fillCart(container);
      network.online = false;
      await container.read(orderSubmitProvider.notifier).submit();
      expect(container.read(orderSubmitProvider).hasError, isTrue);
      expect(container.read(orderSubmitProvider.notifier).queued, isFalse);
      expect(container.read(cartProvider).isNotEmpty, isTrue);
      expect(await pending(container), isEmpty);
    });
  }
}
