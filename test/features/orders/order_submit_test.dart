import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/domain/auth_session.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_data.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/orders/application/cart_controller.dart';
import 'package:katalog_siparis/features/orders/application/order_providers.dart';
import 'package:katalog_siparis/features/orders/data/fake_order_repository.dart';
import 'package:katalog_siparis/features/orders/domain/order.dart';
import 'package:katalog_siparis/features/orders/domain/order_line.dart';
import 'package:katalog_siparis/features/orders/presentation/cart_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/auth_overrides.dart';
import '../../helpers/fake_api.dart';

/// Siparisi acar ama istenirse yanit vermez (ag kesilmis gibi).
class _LosesAnswer extends FakeOrderRepository {
  final keys = <String>[];
  final notes = <String?>[];
  bool lose = true;
  Completer<void>? hold;

  @override
  Future<Order> submitOrder({
    required String customerId,
    required String customerName,
    required List<OrderLine> lines,
    required String idempotencyKey,
    String? note,
    int? expectedTotalKurus,
  }) async {
    keys.add(idempotencyKey);
    notes.add(note);
    await hold?.future;
    final order = await super.submitOrder(
      customerId: customerId,
      customerName: customerName,
      lines: lines,
      idempotencyKey: idempotencyKey,
      note: note,
      expectedTotalKurus: expectedTotalKurus,
    );
    if (lose) {
      throw DioException(
        requestOptions: RequestOptions(path: '/orders'),
        type: DioExceptionType.receiveTimeout,
      );
    }
    return order;
  }
}

const _latency = Duration(milliseconds: 200);

final _user = StateProvider<AppUser?>((ref) => demoUser(UserRole.salesRep));

Future<ProviderContainer> _container(_LosesAnswer repo) async {
  final container = ProviderContainer(overrides: [
    ...fakeApi(),
    currentUserProvider.overrideWith((ref) => ref.watch(_user)),
    orderRepositoryProvider.overrideWithValue(repo),
    productRepositoryProvider
        .overrideWithValue(FakeProductRepository(latency: _latency)),
  ]);
  addTearDown(container.dispose);
  container.read(selectedCustomerProvider.notifier).state =
      FakeCustomerRepository.sampleCustomers.first.customer;
  final cream = await FakeProductRepository()
      .getByBarcode(FakeCatalogData.barcodeOf(1), customerId: 'C001');
  container.read(cartProvider.notifier).add(cream!);
  return container;
}

void main() {
  testWidgets(
      'Yanit gelmeyince fiyatlar yenilense de tekrar deneme ayni anahtar ve '
      'notla gider: ikinci siparis acilmaz', (tester) async {
    final repo = _LosesAnswer();
    final container = await _container(repo);
    final router = GoRouter(initialLocation: '/cart', routes: [
      GoRoute(path: '/cart', builder: (_, __) => const CartScreen()),
      GoRoute(
          path: '/orders/:id',
          builder: (_, state) => Text('Detay ${state.pathParameters['id']}')),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();

    final send = find.textContaining('siparişi gönder');
    await tester.enterText(find.byType(TextField).last, 'Kapıya bırakın');
    await tester.tap(send);
    await tester.pumpAndSettle();

    // Baglanti gelince olan: fiyatlar yenilenirken ozet ekrandan kalkar.
    unawaited(container.read(cartProvider.notifier).refreshPrices());
    await tester.pump();
    expect(send, findsNothing);
    await tester.pump(_latency);
    await tester.pumpAndSettle();
    expect(find.text('Kapıya bırakın'), findsOneWidget);

    // Hata bildirimi dugmenin ustunden kalksin.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    repo.lose = false;
    await tester.tap(send);
    await tester.pumpAndSettle();

    expect(repo.keys, hasLength(2));
    expect(repo.keys.toSet(), hasLength(1));
    expect(repo.notes.toSet(), {'Kapıya bırakın'});
    expect((await repo.getOrders()).totalCount, 1);
    expect(tester.takeException(), isNull);
  });

  test('Gonderim surerken baska kullanici girerse onun sepeti silinmez',
      () async {
    final repo = _LosesAnswer()
      ..lose = false
      ..hold = Completer<void>();
    final container = await _container(repo);
    final sub = container.listen(orderSubmitProvider, (_, __) {});
    addTearDown(sub.close);

    final sending = container.read(orderSubmitProvider.notifier).submit();
    await pumpEventQueue();
    container.read(_user.notifier).state = demoUser(UserRole.admin);
    repo.hold!.complete();
    await sending;

    expect(container.read(cartProvider).isNotEmpty, isTrue);
  });
}
