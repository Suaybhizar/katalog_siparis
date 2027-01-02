import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_data.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/orders/application/cart_controller.dart';
import 'package:katalog_siparis/features/orders/application/order_providers.dart';
import 'package:katalog_siparis/features/orders/data/api_order_repository.dart';
import 'package:katalog_siparis/features/orders/data/fake_order_repository.dart';
import 'package:katalog_siparis/features/orders/domain/order.dart';
import 'package:katalog_siparis/features/orders/domain/order_line.dart';
import 'package:katalog_siparis/features/orders/domain/order_status.dart';
import 'package:katalog_siparis/features/orders/domain/order_summary.dart';

const _line = OrderLine(
  barcode: '8690000000011',
  productName: 'Krem',
  unitsPerCase: 12,
  quantity: 24,
  unitPriceKurus: 1000,
  vatRate: 20,
);

Map<String, dynamic> _detail({int id = 7}) => {
      'id': id,
      'orderNumber': 'SP-2026-00000$id',
      'customerId': 3,
      'customerTitle': 'Test Eczanesi',
      'status': 'Submitted',
      'note': null,
      'createdAt': '2026-12-23T07:00:00Z',
      'submittedAt': '2026-12-23T07:00:00Z',
      'subtotalExVat': '1234.56',
      'vatTotal': '246.91',
      'grandTotal': '1481.47',
      'items': [
        {
          'id': 1,
          'barcode': '8690000000011',
          'productName': 'Krem',
          'quantity': 24,
          'unitPriceExVat': '100.00',
          'vatRate': 20.00,
          'discountRate': 10.5,
          'lineDiscount': '252.00',
          'lineTotalExVat': '2148.00',
          'lineVat': '429.60',
        }
      ],
      'history': <Object>[],
      'allowedTransitions': <Object>[],
    };

class _Server implements HttpClientAdapter {
  _Server(this.status, this.body);

  final int status;
  final Object body;
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    last = options;
    return ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType]
    });
  }

  @override
  void close({bool force = false}) {}
}

ApiOrderRepository _api(_Server server) => ApiOrderRepository(
    Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = server);

/// Ilk gonderimi ag hatasiyla dusuren, sonrakileri gecen sahte depo.
class _FlakyOrders extends FakeOrderRepository {
  bool fail = true;
  final keys = <String>[];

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
    if (fail) throw Exception('ağ yok');
    return super.submitOrder(
        customerId: customerId,
        customerName: customerName,
        lines: lines,
        idempotencyKey: idempotencyKey,
        note: note);
  }
}

void main() {
  group('ApiOrderRepository.submitOrder', () {
    for (final status in [201, 200]) {
      test('$status yaniti ayni bicimde ayristirilir; govde sozlesmeye uyar',
          () async {
        final server = _Server(status, _detail());
        final order = await _api(server).submitOrder(
          customerId: '3',
          customerName: 'x',
          lines: const [_line],
          idempotencyKey: 'abc',
          note: 'acil',
        );

        expect(server.last!.method, 'POST');
        expect(server.last!.path, '/orders');
        expect(server.last!.data, {
          'customerId': 3,
          'note': 'acil',
          'idempotencyKey': 'abc',
          'items': [
            {'barcode': '8690000000011', 'quantity': 24},
          ],
        });
        expect(order.displayNumber, 'SP-2026-000007');
      });
    }

    test('detay: metin tutarlar kurusa cevrilir, toplam sunucudan gelir',
        () async {
      final order = await _api(_Server(201, _detail())).submitOrder(
          customerId: '3',
          customerName: 'x',
          lines: const [_line],
          idempotencyKey: 'abc');

      expect(order.subtotalKurus, 123456);
      expect(order.vatKurus, 24691);
      // Satirlardan yeniden hesaplansa 214800 + 42960 olurdu.
      expect(order.grandTotalKurus, 148147);
      final line = order.lines.single;
      expect(line.quantity, 24);
      expect(line.unitsPerCase, 1);
      expect(line.discountRate, 10.5);
      expect(line.lineDiscountKurus, 25200);
      expect(line.netKurus, 214800);
      expect(line.vatKurus, 42960);
    });
  });

  test('ApiOrderRepository.getOrders sayfa JSON\'unu okur', () async {
    final server = _Server(200, {
      'items': [
        {
          'id': 5,
          'orderNumber': 'SP-2026-000005',
          'customerId': 3,
          'customerTitle': 'Test Eczanesi',
          'status': 'Submitted',
          'createdAt': '2026-12-23T07:00:00Z',
          'submittedAt': null,
          'lineCount': 2,
          'totalQuantity': 30,
          'subtotalExVat': '100.00',
          'vatTotal': '20.00',
          'grandTotal': '1234.56',
        }
      ],
      'page': 1,
      'pageSize': 20,
      'totalCount': 45,
    });

    final page = await _api(server).getOrders();

    expect(server.last!.queryParameters, {'page': 1, 'pageSize': 20});

    await _api(server).getOrders(status: OrderStatus.cancelled);
    expect(server.last!.queryParameters,
        {'page': 1, 'pageSize': 20, 'status': 'Cancelled'});
    expect(page.hasMore, isTrue);
    final o = page.items.single;
    expect(o.number, 'SP-2026-000005');
    expect(o.lineCount, 2);
    expect(o.totalQuantity, 30);
    expect(o.grandTotalKurus, 123456);
  });

  group('FakeOrderRepository', () {
    test('numara biçimi ve ayni anahtarla tek siparis', () async {
      final repo = FakeOrderRepository();
      final a = await repo.submitOrder(
          customerId: 'C1',
          customerName: 'M',
          lines: const [_line],
          idempotencyKey: 'k');
      final b = await repo.submitOrder(
          customerId: 'C1',
          customerName: 'M',
          lines: const [_line],
          idempotencyKey: 'k');

      expect(a.displayNumber, matches(RegExp(r'^SP-\d{4}-\d{6}$')));
      expect(b.id, a.id);
      expect((await repo.getOrders()).totalCount, 1);
    });

    test('sayfalama', () async {
      final repo = FakeOrderRepository();
      for (var i = 0; i < 5; i++) {
        await repo.submitOrder(
            customerId: 'C1',
            customerName: 'M',
            lines: const [_line],
            idempotencyKey: 'k$i');
      }
      final p1 = await repo.getOrders(page: 1, pageSize: 2);
      final p3 = await repo.getOrders(page: 3, pageSize: 2);
      expect(p1.items.length, 2);
      expect(p1.hasMore, isTrue);
      expect(p3.items.length, 1);
      expect(p3.hasMore, isFalse);
    });
  });

  group('Saglayicilar', () {
    late ProviderContainer container;
    late _FlakyOrders orders;
    late FakeProductRepository products;

    setUp(() {
      orders = _FlakyOrders();
      products = FakeProductRepository();
      container = ProviderContainer(overrides: [
        orderRepositoryProvider.overrideWithValue(orders),
        productRepositoryProvider.overrideWithValue(products),
      ]);
    });
    tearDown(() => container.dispose());

    test('loadMore ikinci sayfayi ekler, son sayfadan sonra istek atmaz',
        () async {
      for (var i = 0; i < 25; i++) {
        orders.fail = false;
        await orders.submitOrder(
            customerId: 'C1',
            customerName: 'M',
            lines: const [_line],
            idempotencyKey: 'p$i');
      }
      orders.keys.clear();
      final sub = container.listen(ordersProvider, (_, __) {});
      final first = await container.read(ordersProvider.future);
      expect(first.items.length, 20);
      expect(first.hasMore, isTrue);

      final controller = container.read(ordersProvider.notifier);
      await Future.wait([controller.loadMore(), controller.loadMore()]);
      final second = container.read(ordersProvider).requireValue;
      expect(second.items.length, 25);
      expect(second.hasMore, isFalse);

      var calls = 0;
      final counting = _CountingOrders(orders, () => calls++);
      final c2 = ProviderContainer(
          overrides: [orderRepositoryProvider.overrideWithValue(counting)]);
      addTearDown(c2.dispose);
      c2.listen(ordersProvider, (_, __) {});
      await c2.read(ordersProvider.future);
      await c2.read(ordersProvider.notifier).loadMore();
      await c2.read(ordersProvider.notifier).loadMore();
      expect(calls, 2, reason: 'ilk sayfa + ikinci sayfa; sonrasi yok');
      sub.close();
    });

    test('ag hatasindan sonra ayni anahtar, basaridan sonra yeni anahtar',
        () async {
      container.read(selectedCustomerProvider.notifier).state =
          FakeCustomerRepository.sampleCustomers.first.customer;
      await container.read(cartProvider.notifier).pricesSettled;
      final product = (await products.getByBarcode(FakeCatalogData.barcodeOf(1),
          customerId: container.read(pricingCustomerIdProvider)))!;
      container.read(cartProvider.notifier).add(product);

      final sub = container.listen(orderSubmitProvider, (_, __) {});
      final controller = container.read(orderSubmitProvider.notifier);

      await controller.submit();
      expect(container.read(orderSubmitProvider).hasError, isTrue);
      await controller.submit();
      expect(orders.keys.length, 2);
      expect(orders.keys[1], orders.keys[0]);
      expect(orders.keys[0], matches(RegExp(r'^[0-9a-f]{32}$')));

      orders.fail = false;
      expect(await controller.submit(), isNotNull);
      expect(orders.keys[2], orders.keys[0]);

      container.read(cartProvider.notifier).add(product);
      await controller.submit();
      expect(orders.keys[3], isNot(orders.keys[0]));
      sub.close();
    });
  });
}

/// getOrders cagrilarini sayan sarmal.
class _CountingOrders extends FakeOrderRepository {
  _CountingOrders(this._inner, this._onCall);

  final FakeOrderRepository _inner;
  final void Function() _onCall;

  @override
  Future<OrderPage> getOrders(
      {int page = 1, int pageSize = 20, OrderStatus? status}) {
    _onCall();
    return _inner.getOrders(page: page, pageSize: pageSize, status: status);
  }
}
