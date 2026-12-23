import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/app.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/domain/auth_session.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/catalog_search_field.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/product_card.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/customers/domain/customer_detail.dart';
import 'package:katalog_siparis/features/customers/domain/customer_query.dart';
import 'package:katalog_siparis/features/customers/domain/customer_repository.dart';
import 'package:katalog_siparis/features/customers/presentation/widgets/own_customer_status.dart';
import 'package:katalog_siparis/features/orders/application/order_providers.dart';
import 'package:katalog_siparis/features/orders/data/fake_order_repository.dart';
import 'package:katalog_siparis/features/orders/domain/order.dart';
import 'package:katalog_siparis/features/orders/domain/order_line.dart';
import 'package:katalog_siparis/features/orders/domain/order_status.dart';
import 'package:katalog_siparis/features/orders/domain/order_status_change.dart';
import 'package:katalog_siparis/features/orders/presentation/cart_screen.dart';
import 'package:katalog_siparis/features/orders/presentation/order_detail_screen.dart';
import 'package:katalog_siparis/features/orders/presentation/widgets/order_status_chip.dart';

import '../../helpers/auth_overrides.dart';

const _cream = 'Nemlendirici Yüz Kremi 50 ml';
const _customerName = 'Güzellik Dünyası Kozmetik';
final _firstNumber = 'SP-${DateTime.now().year}-000001';

const _phone = Size(400, 860);
const _wide = Size(1280, 900);

Future<void> _pumpApp(WidgetTester tester, Size size,
    {List<Override> extra = const []}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [...signedInAs(UserRole.dealer), ...extra],
    child: const App(),
  ));
  await tester.pumpAndSettle();
}

Future<void> _searchFor(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).first, text);
  await tester.pump(CatalogSearchField.debounce);
  await tester.pumpAndSettle();
}

Finder _addButtonOf(String productName) => find.descendant(
      of: find.widgetWithText(ProductCard, productName),
      matching: find.byIcon(Icons.add_shopping_cart_rounded),
    );

Finder _chip(String label) => find.descendant(
    of: find.byType(OrderStatusChip), matching: find.text(label));

Finder _cancelButton() =>
    find.widgetWithText(OutlinedButton, OrderStatus.cancelled.actionLabel);

/// Bayinin kendi siparisi; sahip kurali icin createdByUserId bayi kullanicisi.
FakeOrderRecord _dealerOrder(OrderStatus status, AppUser dealer) =>
    FakeOrderRecord(
      order: Order(
        id: 'S-00007',
        number: 'SP-2026-000007',
        customerId: 'C001',
        customerName: _customerName,
        createdAt: DateTime.utc(2026, 12, 23, 7),
        status: status,
        lines: const [
          OrderLine(
            barcode: '8690000000011',
            productName: _cream,
            unitsPerCase: 24,
            quantity: 2,
            unitPriceKurus: 7500,
            vatRate: 20,
          ),
        ],
        history: [
          OrderStatusChange(
            from: null,
            to: status,
            changedByName: dealer.fullName,
            changedAt: DateTime.utc(2026, 12, 23, 7),
          ),
        ],
      ),
      createdByUserId: dealer.id,
    );

Future<void> _pumpDetail(WidgetTester tester, FakeOrderRecord record) async {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final user = demoUser(UserRole.dealer);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      currentUserProvider.overrideWithValue(user),
      orderRepositoryProvider.overrideWithValue(FakeOrderRepository(
        currentUser: () => user,
        clock: () => DateTime.utc(2026, 12, 23, 9, 30),
        initialOrders: [record],
      )),
    ],
    child: const MaterialApp(home: OrderDetailScreen(orderId: 'S-00007')),
  ));
  await tester.pumpAndSettle();
}

/// Ilk musteri sorgusunda hata verir, sonrakiler gercek sahte depoya gider.
class _FailFirstCustomerRepository implements CustomerRepository {
  _FailFirstCustomerRepository(this.inner);

  final CustomerRepository inner;
  bool _failed = false;

  @override
  Future<CustomerPage> getCustomers(CustomerQuery query) async {
    if (!_failed) {
      _failed = true;
      throw StateError('Sunucuya ulaşılamadı.');
    }
    return inner.getCustomers(query);
  }

  @override
  Future<CustomerDetail> getCustomer(String id) => inner.getCustomer(id);

  @override
  Future<CustomerDetail> createCustomer(CustomerDraft draft) =>
      inner.createCustomer(draft);

  @override
  Future<CustomerDetail> updateCustomer(String id, CustomerDraft draft,
          {required String rowVersion}) =>
      inner.updateCustomer(id, draft, rowVersion: rowVersion);

  @override
  Future<void> deleteCustomer(String id) => inner.deleteCustomer(id);

  @override
  Future<List<LookupOption>> getPriceListOptions() =>
      inner.getPriceListOptions();

  @override
  Future<List<LookupOption>> getSalesRepOptions() => inner.getSalesRepOptions();
}

void main() {
  for (final (name, size) in const [
    ('telefon', _phone),
    ('genis ekran', _wide),
  ]) {
    testWidgets('Bayi kendi firmasi adina siparis verir ve iptal eder ($name)',
        (tester) async {
      await _pumpApp(tester, size);
      await _searchFor(tester, 'nemlendirici');

      // Bayinin musterisi kendi kaydina sabitlenir: bayi fiyati gorunur.
      expect(find.text('₺75,00 + KDV', findRichText: true), findsOneWidget);

      // Her dokunus 1 adet ekler.
      await tester.tap(_addButtonOf(_cream));
      await tester.tap(_addButtonOf(_cream));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sepet'));
      await tester.pumpAndSettle();

      expect(find.text('1 ürün · 2 adet'), findsOneWidget);
      expect(find.text('Müşteri seç'), findsNothing);

      await tester.ensureVisible(find.text('Siparişi gönder'));
      await tester.tap(find.text('Siparişi gönder'));
      await tester.pumpAndSettle();

      // Detay: gonderildi, iptal var, onay yok.
      expect(find.text('Sipariş $_firstNumber'), findsOneWidget);
      expect(_chip('Gönderildi'), findsOneWidget);
      expect(_cancelButton(), findsOneWidget);
      expect(find.text('Onayla'), findsNothing);

      await tester.tap(_cancelButton());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Siparişi iptal et'));
      await tester.pumpAndSettle();

      expect(_chip('İptal'), findsOneWidget);
      expect(_cancelButton(), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Onaylanan siparis iptal edilemez: hata mesaji, ekran yenilenir',
      (tester) async {
    final dealer = demoUser(UserRole.dealer);
    final record = _dealerOrder(OrderStatus.submitted, dealer);
    await _pumpDetail(tester, record);

    expect(_cancelButton(), findsOneWidget);

    // Firma siparisi bu arada onayladi.
    record.order = record.order.copyWith(status: OrderStatus.approved);

    await tester.tap(_cancelButton());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Siparişi iptal et'));
    await tester.pumpAndSettle();

    expect(find.textContaining('firmayla görüşün'), findsOneWidget);
    expect(_chip('Onaylandı'), findsOneWidget);
    expect(_cancelButton(), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Onaylandi durumundaki kendi siparisinde iptal dugmesi yok',
      (tester) async {
    final dealer = demoUser(UserRole.dealer);
    await _pumpDetail(tester, _dealerOrder(OrderStatus.approved, dealer));

    expect(_chip('Onaylandı'), findsOneWidget);
    expect(_cancelButton(), findsNothing);
    expect(find.text('Bu sipariş için yapabileceğiniz bir adım yok.'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Musteri kaydi alinamazsa sepette Tekrar dene gorunur',
      (tester) async {
    await _pumpApp(tester, _wide, extra: [
      customerRepositoryProvider.overrideWith(
        (ref) => _FailFirstCustomerRepository(FakeCustomerRepository()),
      ),
    ]);
    await _searchFor(tester, 'nemlendirici');

    await tester.tap(_addButtonOf(_cream));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sepet'));
    await tester.pumpAndSettle();

    final inCart = find.descendant(
      of: find.byType(CartScreen),
      matching: find.byType(OwnCustomerStatus),
    );
    expect(
      find.descendant(
          of: inCart, matching: find.text('Müşteri kaydınız alınamadı.')),
      findsOneWidget,
    );
    expect(find.text('Siparişi gönder'), findsNothing);

    await tester
        .tap(find.descendant(of: inCart, matching: find.text('Tekrar dene')));
    await tester.pumpAndSettle();

    expect(find.text('Müşteri kaydınız alınamadı.'), findsNothing);
    expect(find.text('Siparişi gönder'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
