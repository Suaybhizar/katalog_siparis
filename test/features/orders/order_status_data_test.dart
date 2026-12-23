import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/auth/domain/auth_session.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/orders/data/api_order_repository.dart';
import 'package:katalog_siparis/features/orders/data/fake_order_repository.dart';
import 'package:katalog_siparis/features/orders/domain/order.dart';
import 'package:katalog_siparis/features/orders/domain/order_action_exception.dart';
import 'package:katalog_siparis/features/orders/domain/order_line.dart';
import 'package:katalog_siparis/features/orders/domain/order_status.dart';
import 'package:katalog_siparis/features/orders/domain/order_workflow.dart';

const _line = OrderLine(
  barcode: '8690000000011',
  productName: 'Krem',
  quantity: 2,
  unitPriceKurus: 1000,
  vatRate: 20,
);

AppUser _user(int id, UserRole role, {String? customerId}) => AppUser(
    id: id,
    email: '$id@x',
    fullName: 'Kullanıcı $id',
    role: role,
    customerId: customerId);

FakeOrderRecord _record(OrderStatus status, {int? createdBy}) =>
    FakeOrderRecord(
      order: Order(
        id: 'S-1',
        customerId: 'C001',
        customerName: 'Müşteri',
        createdAt: DateTime.utc(2026, 12, 23, 7),
        status: status,
        lines: const [_line],
      ),
      createdByUserId: createdBy,
    );

/// Son istegi kaydeden ve sabit JSON donen sahte sunucu.
class _Server implements HttpClientAdapter {
  _Server(this.body);

  final Map<String, dynamic> body;
  RequestOptions? last;
  Object? lastData;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    last = options;
    lastData = options.data;
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType]
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('OrderWorkflow (sunucu kurallarinin kopyasi)', () {
    test('ileri akis ve iptal; teslim ve iptal son durum', () {
      expect(OrderWorkflow.nextStatuses(OrderStatus.draft),
          [OrderStatus.submitted, OrderStatus.cancelled]);
      expect(OrderWorkflow.nextStatuses(OrderStatus.shipped),
          [OrderStatus.delivered, OrderStatus.cancelled]);
      expect(OrderWorkflow.nextStatuses(OrderStatus.delivered), isEmpty);
      expect(OrderWorkflow.nextStatuses(OrderStatus.cancelled), isEmpty);
      expect(
          OrderWorkflow.canTransition(OrderStatus.draft, OrderStatus.approved),
          isFalse);
    });

    test('rol kurallari', () {
      for (final role in [UserRole.admin, UserRole.staff]) {
        expect(
            OrderWorkflow.allowedFor(role,
                createdByUser: false, from: OrderStatus.submitted),
            [OrderStatus.approved, OrderStatus.cancelled]);
      }
      expect(
          OrderWorkflow.allowedFor(UserRole.salesRep,
              createdByUser: true, from: OrderStatus.draft),
          [OrderStatus.submitted, OrderStatus.cancelled]);
      expect(
          OrderWorkflow.allowedFor(UserRole.salesRep,
              createdByUser: false, from: OrderStatus.draft),
          isEmpty);
      expect(
          OrderWorkflow.allowedFor(UserRole.salesRep,
              createdByUser: true, from: OrderStatus.submitted),
          isEmpty);
      expect(
          OrderWorkflow.allowedFor(UserRole.dealer,
              createdByUser: true, from: OrderStatus.draft),
          isEmpty);
      // Bayi yalnizca Gonderildi durumundan iptal eder (D-044).
      for (final from in OrderStatus.values) {
        for (final own in [true, false]) {
          expect(
              OrderWorkflow.allowedFor(UserRole.dealer,
                  createdByUser: own, from: from),
              from == OrderStatus.submitted ? [OrderStatus.cancelled] : isEmpty,
              reason: from.name);
        }
      }
    });

    test('API adlari', () {
      expect(OrderStatus.preparing.apiName, 'Preparing');
      expect(OrderStatus.fromApi('Shipped'), OrderStatus.shipped);
      expect(() => OrderStatus.fromApi('Lost'), throwsFormatException);
    });
  });

  group('FakeOrderRepository durum gecisi', () {
    late AppUser? user;
    FakeOrderRepository repo(FakeOrderRecord record) => FakeOrderRepository(
          currentUser: () => user,
          clock: () => DateTime.utc(2026, 12, 23, 9),
          initialOrders: [record],
        );

    test('personel onaylar; gecmise yazilir, yeni dugmeler gelir', () async {
      user = _user(2, UserRole.staff);
      final r = repo(_record(OrderStatus.submitted, createdBy: 3));

      final order =
          await r.changeStatus('S-1', OrderStatus.approved, note: '  tamam ');

      expect(order.status, OrderStatus.approved);
      expect(order.allowedTransitions,
          [OrderStatus.preparing, OrderStatus.cancelled]);
      final last = order.history.last;
      expect(last.from, OrderStatus.submitted);
      expect(last.to, OrderStatus.approved);
      expect(last.changedByName, 'Kullanıcı 2');
      expect(last.note, 'tamam');
      expect((await r.getOrder('S-1'))!.status, OrderStatus.approved);
    });

    test('gecersiz gecis reddedilir, durum degismez', () async {
      user = _user(1, UserRole.admin);
      final r = repo(_record(OrderStatus.delivered));

      await expectLater(r.changeStatus('S-1', OrderStatus.cancelled),
          throwsA(isA<OrderActionException>()));
      expect((await r.getOrder('S-1'))!.status, OrderStatus.delivered);
    });

    test('temsilci kendi taslagini gonderir, baskasininkini gonderemez',
        () async {
      user = _user(3, UserRole.salesRep);
      final own = repo(_record(OrderStatus.draft, createdBy: 3));
      expect((await own.getOrder('S-1'))!.allowedTransitions,
          [OrderStatus.submitted, OrderStatus.cancelled]);
      expect((await own.changeStatus('S-1', OrderStatus.submitted)).status,
          OrderStatus.submitted);

      final other = repo(_record(OrderStatus.draft, createdBy: 1));
      expect((await other.getOrder('S-1'))!.allowedTransitions, isEmpty);
      await expectLater(other.changeStatus('S-1', OrderStatus.submitted),
          throwsA(isA<OrderActionException>()));
    });

    test('bayi firmanin girdigi siparisi onaydan once iptal eder', () async {
      user = _user(4, UserRole.dealer, customerId: 'C001');
      final r = repo(_record(OrderStatus.submitted, createdBy: 1));

      expect((await r.getOrder('S-1'))!.allowedTransitions,
          [OrderStatus.cancelled]);
      await expectLater(r.changeStatus('S-1', OrderStatus.approved),
          throwsA(isA<OrderActionException>()));
      final order = await r.changeStatus('S-1', OrderStatus.cancelled);
      expect(order.status, OrderStatus.cancelled);
      expect(order.history.last.changedByName, 'Kullanıcı 4');
    });

    test('bayi onaylanmis siparisi iptal edemez, nedeni soylenir', () async {
      user = _user(4, UserRole.dealer, customerId: 'C001');
      final r = repo(_record(OrderStatus.approved, createdBy: 4));

      expect((await r.getOrder('S-1'))!.allowedTransitions, isEmpty);
      await expectLater(
          r.changeStatus('S-1', OrderStatus.cancelled),
          throwsA(isA<OrderActionException>().having(
              (e) => e.message, 'message', contains('firmayla görüşün'))));
      expect((await r.getOrder('S-1'))!.status, OrderStatus.approved);
    });

    test('durum filtresi yalnizca o durumu verir', () async {
      user = _user(1, UserRole.admin);
      final r = repo(_record(OrderStatus.approved));

      expect((await r.getOrders(status: OrderStatus.approved)).totalCount, 1);
      expect((await r.getOrders(status: OrderStatus.cancelled)).items, isEmpty);
    });

    test('bayi baska musterinin siparisini goremez ve adina veremez', () async {
      user = _user(4, UserRole.dealer, customerId: 'C002');
      final r = repo(_record(OrderStatus.submitted, createdBy: 1));

      expect((await r.getOrders()).items, isEmpty);
      expect(await r.getOrder('S-1'), isNull);
      await expectLater(r.changeStatus('S-1', OrderStatus.cancelled),
          throwsA(isA<OrderActionException>()));
      await expectLater(
          r.submitOrder(
              customerId: 'C001',
              customerName: 'M',
              lines: const [_line],
              idempotencyKey: 'k1'),
          throwsA(isA<OrderActionException>()));
    });

    test('gonderilen sipariste gecmis Taslak -> Gonderildi', () async {
      user = _user(3, UserRole.salesRep);
      final r = FakeOrderRepository(currentUser: () => user);

      final order = await r.submitOrder(
          customerId: 'C001',
          customerName: 'M',
          lines: const [_line],
          idempotencyKey: 'k1');

      expect(order.history.map((h) => (h.from, h.to)), [
        (null, OrderStatus.draft),
        (OrderStatus.draft, OrderStatus.submitted),
      ]);
    });
  });

  group('ApiOrderRepository', () {
    final json = {
      'id': 12,
      'orderNumber': 'SP-2026-000012',
      'customerId': 3,
      'customerTitle': 'Test Eczanesi',
      'status': 'Submitted',
      'note': null,
      'createdAt': '2026-12-23T07:00:00Z',
      'submittedAt': '2026-12-23T07:05:00Z',
      'subtotalExVat': '269.70',
      'vatTotal': '53.94',
      'grandTotal': '323.64',
      'items': [
        {
          'id': 1,
          'barcode': '8690000000011',
          'productName': 'Krem',
          'quantity': 3,
          'unitPriceExVat': '89.90',
          'vatRate': 20.00,
          'discountRate': 0,
          'lineDiscount': '0.00',
          'lineTotalExVat': '269.70',
          'lineVat': '53.94',
        }
      ],
      'history': [
        {
          'fromStatus': null,
          'toStatus': 'Draft',
          'changedByUserId': 3,
          'changedByName': 'Örnek Satış Temsilcisi',
          'changedAt': '2026-12-23T07:00:00Z',
          'note': null,
        },
        {
          'fromStatus': 'Draft',
          'toStatus': 'Submitted',
          'changedByUserId': 3,
          'changedByName': 'Örnek Satış Temsilcisi',
          'changedAt': '2026-12-23T07:05:00Z',
          'note': 'acil',
        },
      ],
      'allowedTransitions': ['Approved', 'Cancelled'],
    };

    test('detay JSON okunur', () async {
      final server = _Server(json);
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
        ..httpClientAdapter = server;

      final order = (await ApiOrderRepository(dio).getOrder('12'))!;

      expect(server.last!.path, '/orders/12');
      expect(order.displayNumber, 'SP-2026-000012');
      expect(order.customerName, 'Test Eczanesi');
      expect(order.status, OrderStatus.submitted);
      expect(order.lines.single.unitPriceKurus, 8990);
      expect(order.lines.single.quantity, 3);
      expect(order.history.last.from, OrderStatus.draft);
      expect(order.history.last.note, 'acil');
      expect(
          order.history.first.changedAt.toUtc(), DateTime.utc(2026, 12, 23, 7));
      expect(order.allowedTransitions,
          [OrderStatus.approved, OrderStatus.cancelled]);
    });

    test('durum degisikligi API adiyla gonderilir', () async {
      final server = _Server(json);
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
        ..httpClientAdapter = server;

      await ApiOrderRepository(dio)
          .changeStatus('12', OrderStatus.approved, note: 'ok');

      expect(server.last!.method, 'POST');
      expect(server.last!.path, '/orders/12/status');
      expect(server.lastData, {'toStatus': 'Approved', 'note': 'ok'});
    });
  });
}
