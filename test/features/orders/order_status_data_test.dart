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
import 'package:katalog_siparis/features/orders/domain/order_status_change.dart';
import 'package:katalog_siparis/features/orders/domain/order_workflow.dart';

const _line = OrderLine(
  barcode: '8690000000011',
  productName: 'Krem',
  quantity: 2,
  unitPriceKurus: 1000,
  vatRate: 20,
);

const _noPermissionMessage = 'Sipariş durumunu değiştirme izniniz yok; '
    'yöneticinizden izin isteyin.';

AppUser _user(int id, UserRole role, {String? customerId}) => AppUser(
    id: id,
    email: '$id@x',
    fullName: 'Kullanıcı $id',
    role: role,
    customerId: customerId);

FakeOrderRecord _record(OrderStatus status,
        {int? createdBy, List<OrderStatusChange> history = const []}) =>
    FakeOrderRecord(
      order: Order(
        id: 'S-1',
        customerId: 'C001',
        customerName: 'Müşteri',
        createdAt: DateTime.utc(2026, 12, 23, 7),
        status: status,
        lines: const [_line],
        history: history,
      ),
      createdByUserId: createdBy,
    );

/// Durum makinesinin tablosu; kural matrisinin beklenen değerleri buradan
/// okunur, uygulamadaki kod buradan kopyalanmaz.
const _legal = {
  OrderStatus.draft: {OrderStatus.submitted, OrderStatus.cancelled},
  OrderStatus.submitted: {OrderStatus.approved, OrderStatus.cancelled},
  OrderStatus.approved: {OrderStatus.preparing, OrderStatus.cancelled},
  OrderStatus.preparing: {OrderStatus.shipped, OrderStatus.cancelled},
  OrderStatus.shipped: {OrderStatus.delivered, OrderStatus.cancelled},
};

/// Faz 11 kurali: Admin her gecisi yapar; Personel ve Temsilci izinsizken
/// yalnizca kendi siparisinde Taslak->Gonderildi/Iptal ve Gonderildi->Iptal
/// yapar, izinliyken her gecisi yapar; Bayi yalnizca kendi musterisinin
/// Gonderildi siparisini iptal eder (izin kapsam disi).
bool _expectedAllowed({
  required UserRole role,
  required bool own,
  required bool permitted,
  required OrderStatus from,
  required OrderStatus to,
}) {
  if (!(_legal[from] ?? const <OrderStatus>{}).contains(to)) return false;
  switch (role) {
    case UserRole.admin:
      return true;
    case UserRole.dealer:
      return from == OrderStatus.submitted && to == OrderStatus.cancelled;
    case UserRole.staff:
    case UserRole.salesRep:
      final ownEarly = own &&
          ((from == OrderStatus.draft &&
                  (to == OrderStatus.submitted ||
                      to == OrderStatus.cancelled)) ||
              (from == OrderStatus.submitted && to == OrderStatus.cancelled));
      return ownEarly || permitted;
  }
}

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

    test('izinsiz rol kurallari (eski kural + izin yok)', () {
      expect(
          OrderWorkflow.allowedFor(UserRole.admin,
              createdByUser: false,
              hasPermission: false,
              from: OrderStatus.submitted),
          [OrderStatus.approved, OrderStatus.cancelled]);
      // Personel ve Temsilci baskasinin Gonderildi siparisinde dugme gormez.
      for (final role in [UserRole.staff, UserRole.salesRep]) {
        expect(
            OrderWorkflow.allowedFor(role,
                createdByUser: false,
                hasPermission: false,
                from: OrderStatus.submitted),
            isEmpty);
      }
      expect(
          OrderWorkflow.allowedFor(UserRole.salesRep,
              createdByUser: true,
              hasPermission: false,
              from: OrderStatus.draft),
          [OrderStatus.submitted, OrderStatus.cancelled]);
      expect(
          OrderWorkflow.allowedFor(UserRole.salesRep,
              createdByUser: false,
              hasPermission: false,
              from: OrderStatus.draft),
          isEmpty);
      // Kendi Gonderildi siparisini iptal edebilir, onaylayamaz.
      expect(
          OrderWorkflow.allowedFor(UserRole.staff,
              createdByUser: true,
              hasPermission: false,
              from: OrderStatus.submitted),
          [OrderStatus.cancelled]);
      expect(
          OrderWorkflow.allowedFor(UserRole.dealer,
              createdByUser: true,
              hasPermission: false,
              from: OrderStatus.draft),
          isEmpty);
      // Bayi yalnizca Gonderildi durumundan iptal eder (D-044).
      for (final from in OrderStatus.values) {
        for (final own in [true, false]) {
          expect(
              OrderWorkflow.allowedFor(UserRole.dealer,
                  createdByUser: own, hasPermission: false, from: from),
              from == OrderStatus.submitted ? [OrderStatus.cancelled] : isEmpty,
              reason: from.name);
        }
      }
    });

    test('izinli Personel ve Temsilci her siparişte geçerli geçişi görür', () {
      for (final role in [UserRole.staff, UserRole.salesRep]) {
        expect(
            OrderWorkflow.allowedFor(role,
                createdByUser: false,
                hasPermission: true,
                from: OrderStatus.submitted),
            [OrderStatus.approved, OrderStatus.cancelled],
            reason: role.name);
        expect(
            OrderWorkflow.allowedFor(role,
                createdByUser: false,
                hasPermission: true,
                from: OrderStatus.shipped),
            [OrderStatus.delivered, OrderStatus.cancelled],
            reason: role.name);
      }
    });

    test('kural matrisi: rol x sahiplik x izin x geçiş tamamı', () {
      var checked = 0;
      for (final role in UserRole.values) {
        for (final own in [true, false]) {
          for (final permitted in [true, false]) {
            for (final from in OrderStatus.values) {
              for (final to in OrderStatus.values) {
                final expected = _expectedAllowed(
                    role: role,
                    own: own,
                    permitted: permitted,
                    from: from,
                    to: to);
                expect(
                    OrderWorkflow.isAllowed(role,
                        createdByUser: own,
                        hasPermission: permitted,
                        from: from,
                        to: to),
                    expected,
                    reason: '${role.name} own=$own izin=$permitted '
                        '${from.name}->${to.name}');
                checked++;
              }
            }
          }
        }
      }
      expect(checked, UserRole.values.length * 2 * 2 * 49);
    });

    test('izinsiz kural, izinli kuralin alt kumesidir (izin asla daraltmaz)',
        () {
      for (final role in UserRole.values) {
        for (final own in [true, false]) {
          for (final from in OrderStatus.values) {
            for (final to in OrderStatus.values) {
              final without = OrderWorkflow.isAllowed(role,
                  createdByUser: own, hasPermission: false, from: from, to: to);
              final with_ = OrderWorkflow.isAllowed(role,
                  createdByUser: own, hasPermission: true, from: from, to: to);
              if (without) expect(with_, isTrue, reason: role.name);
            }
          }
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
    FakeOrderRepository repo(FakeOrderRecord record,
            {String? Function(AppUser)? grantedBy}) =>
        FakeOrderRepository(
          currentUser: () => user,
          permissionGrantedBy: grantedBy,
          clock: () => DateTime.utc(2026, 12, 23, 9),
          initialOrders: [record],
        );

    test('izinli personel onaylar; gecmiste izni veren yazilir', () async {
      user = _user(2, UserRole.staff);
      final r = repo(_record(OrderStatus.submitted, createdBy: 3),
          grantedBy: (_) => 'Yönetici Ali');

      final order =
          await r.changeStatus('S-1', OrderStatus.approved, note: '  tamam ');

      expect(order.status, OrderStatus.approved);
      expect(order.allowedTransitions,
          [OrderStatus.preparing, OrderStatus.cancelled]);
      final last = order.history.last;
      expect(last.from, OrderStatus.submitted);
      expect(last.to, OrderStatus.approved);
      expect(last.changedByName, 'Kullanıcı 2');
      expect(last.authorizedByName, 'Yönetici Ali');
      expect(last.note, 'tamam');
      expect((await r.getOrder('S-1'))!.status, OrderStatus.approved);
    });

    test(
        'izinsiz personel baskasinin siparisini onaylayamaz; hicbir sey degismez',
        () async {
      user = _user(2, UserRole.staff);
      final r = repo(_record(OrderStatus.submitted, createdBy: 3));

      expect((await r.getOrder('S-1'))!.allowedTransitions, isEmpty);
      await expectLater(
          r.changeStatus('S-1', OrderStatus.approved),
          throwsA(isA<OrderActionException>()
              .having((e) => e.message, 'message', _noPermissionMessage)));
      final order = (await r.getOrder('S-1'))!;
      expect(order.status, OrderStatus.submitted);
      expect(order.history, isEmpty);
    });

    test('izinsiz temsilci baskasinin Taslak siparisini gonderemez', () async {
      user = _user(3, UserRole.salesRep);
      final r = repo(_record(OrderStatus.draft, createdBy: 1));

      await expectLater(
          r.changeStatus('S-1', OrderStatus.submitted),
          throwsA(isA<OrderActionException>()
              .having((e) => e.message, 'message', _noPermissionMessage)));
      expect((await r.getOrder('S-1'))!.status, OrderStatus.draft);
    });

    test('izinli temsilci baskasinin siparisini onaylar, izin veren yazilir',
        () async {
      user = _user(3, UserRole.salesRep);
      final r = repo(_record(OrderStatus.submitted, createdBy: 1),
          grantedBy: (_) => 'Yönetici Ali');

      final order = await r.changeStatus('S-1', OrderStatus.approved);
      expect(order.history.last.authorizedByName, 'Yönetici Ali');
    });

    test('kendi iptali izin gerektirmez: izin veren alani bos', () async {
      user = _user(2, UserRole.staff);
      final r = repo(_record(OrderStatus.submitted, createdBy: 2),
          grantedBy: (_) => 'Yönetici Ali');

      final order = await r.changeStatus('S-1', OrderStatus.cancelled);
      expect(order.status, OrderStatus.cancelled);
      expect(order.history.last.authorizedByName, isNull);
    });

    test('izinsiz kendi iptali: Gonderildi kabul, Onaylandi reddedilir',
        () async {
      user = _user(3, UserRole.salesRep);
      final ok = repo(_record(OrderStatus.submitted, createdBy: 3));
      final cancelled = await ok.changeStatus('S-1', OrderStatus.cancelled);
      expect(cancelled.status, OrderStatus.cancelled);
      expect(cancelled.history.last.authorizedByName, isNull);

      final late = repo(_record(OrderStatus.approved, createdBy: 3));
      await expectLater(late.changeStatus('S-1', OrderStatus.cancelled),
          throwsA(isA<OrderActionException>()));
      expect((await late.getOrder('S-1'))!.status, OrderStatus.approved);
    });

    test('kendi taslagini gonderme izin gerektirmez; izin veren bos', () async {
      user = _user(3, UserRole.salesRep);
      final r = repo(_record(OrderStatus.draft, createdBy: 3),
          grantedBy: (_) => 'Yönetici Ali');

      expect((await r.getOrder('S-1'))!.allowedTransitions,
          [OrderStatus.submitted, OrderStatus.cancelled]);
      final order = await r.changeStatus('S-1', OrderStatus.submitted);
      expect(order.status, OrderStatus.submitted);
      expect(order.history.last.authorizedByName, isNull);
    });

    test('izin yoksa varsayilan: izinli sayilmaz', () async {
      user = _user(2, UserRole.staff);
      final r = repo(_record(OrderStatus.submitted, createdBy: 3));
      expect((await r.getOrder('S-1'))!.allowedTransitions, isEmpty);
    });

    test('gecersiz gecis reddedilir, durum degismez', () async {
      user = _user(1, UserRole.admin);
      final r = repo(_record(OrderStatus.delivered));

      await expectLater(r.changeStatus('S-1', OrderStatus.cancelled),
          throwsA(isA<OrderActionException>()));
      expect((await r.getOrder('S-1'))!.status, OrderStatus.delivered);
    });

    test('admin izinsiz de gecer; gecmiste izin veren bos', () async {
      user = _user(1, UserRole.admin);
      final r = repo(_record(OrderStatus.submitted, createdBy: 3));

      final order = await r.changeStatus('S-1', OrderStatus.approved);
      expect(order.history.last.authorizedByName, isNull);
    });

    test('bayi firmanin girdigi siparisi onaydan once iptal eder', () async {
      user = _user(4, UserRole.dealer, customerId: 'C001');
      final r = repo(_record(OrderStatus.submitted, createdBy: 1),
          grantedBy: (_) => 'Yönetici Ali');

      expect((await r.getOrder('S-1'))!.allowedTransitions,
          [OrderStatus.cancelled]);
      await expectLater(r.changeStatus('S-1', OrderStatus.approved),
          throwsA(isA<OrderActionException>()));
      final order = await r.changeStatus('S-1', OrderStatus.cancelled);
      expect(order.status, OrderStatus.cancelled);
      expect(order.history.last.changedByName, 'Kullanıcı 4');
      expect(order.history.last.authorizedByName, isNull);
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

    test('bayi okurken izin veren gorunmez; yonetici okurken gorunur',
        () async {
      final history = [
        OrderStatusChange(
          from: OrderStatus.draft,
          to: OrderStatus.submitted,
          changedByName: 'Kullanıcı 1',
          changedAt: DateTime.utc(2026, 12, 23, 7),
        ),
        OrderStatusChange(
          from: OrderStatus.submitted,
          to: OrderStatus.approved,
          changedByName: 'Kullanıcı 2',
          changedAt: DateTime.utc(2026, 12, 23, 8),
          authorizedByName: 'Yönetici Ali',
        ),
      ];
      final record = _record(OrderStatus.approved, history: history);

      user = _user(4, UserRole.dealer, customerId: 'C001');
      final dealerView = await repo(record).getOrder('S-1');
      expect(dealerView!.history.map((h) => h.authorizedByName),
          everyElement(isNull));
      expect(dealerView.history.last.changedByName, 'Kullanıcı 2');

      user = _user(1, UserRole.admin);
      final adminView = await repo(record).getOrder('S-1');
      expect(adminView!.history.last.authorizedByName, 'Yönetici Ali');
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
      expect(order.history.every((h) => h.authorizedByName == null), isTrue);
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
      expect(order.history.last.authorizedByName, isNull);
      expect(
          order.history.first.changedAt.toUtc(), DateTime.utc(2026, 12, 23, 7));
      expect(order.allowedTransitions,
          [OrderStatus.approved, OrderStatus.cancelled]);
    });

    test('gecmiste izin veren JSON\'dan okunur', () async {
      final withGrant = {
        ...json,
        'history': [
          ...(json['history'] as List),
          {
            'fromStatus': 'Submitted',
            'toStatus': 'Approved',
            'changedByUserId': 2,
            'changedByName': 'Örnek Personel',
            'changedAt': '2026-12-23T08:00:00Z',
            'note': null,
            'authorizedByName': 'Sistem Yöneticisi',
          },
        ],
        'status': 'Approved',
      };
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
        ..httpClientAdapter = _Server(withGrant);

      final order = (await ApiOrderRepository(dio).getOrder('12'))!;
      expect(order.history.last.authorizedByName, 'Sistem Yöneticisi');
      expect(order.history.last.changedByName, 'Örnek Personel');
      expect(order.history[1].authorizedByName, isNull);
    });

    test('durum degisikligi API adiyla gonderilir; izin alani gonderilmez',
        () async {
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
