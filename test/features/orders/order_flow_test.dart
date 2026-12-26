import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:katalog_siparis/app.dart';
import 'package:katalog_siparis/features/orders/application/order_providers.dart';
import 'package:katalog_siparis/features/orders/data/fake_order_repository.dart';
import 'package:katalog_siparis/features/orders/domain/order.dart';
import 'package:katalog_siparis/features/orders/domain/order_line.dart';
import 'package:katalog_siparis/features/orders/domain/order_repository.dart';
import 'package:katalog_siparis/features/orders/domain/order_status.dart';
import 'package:katalog_siparis/features/orders/domain/order_summary.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/catalog_search_field.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/product_card.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';

import '../../helpers/auth_overrides.dart';

const _cream = 'Nemlendirici Yüz Kremi 50 ml';
const _customer = 'Güzellik Dünyası Kozmetik';
final _firstNumber = 'SP-${DateTime.now().year}-000001';

Future<void> _pumpApp(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
      overrides: signedInAs(UserRole.salesRep), child: const App()));
  await tester.pumpAndSettle();
}

/// Ornek katalog 30 urun; aranan urun ekranin disinda kalmasin.
Future<void> _searchFor(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).first, text);
  await tester.pump(CatalogSearchField.debounce);
  await tester.pumpAndSettle();
}

Finder _addButtonOf(String productName) => find.descendant(
      of: find.widgetWithText(ProductCard, productName),
      matching: find.byIcon(Icons.add_shopping_cart_rounded),
    );

class _RejectingRepository implements OrderRepository {
  _RejectingRepository(this.inner, this.status, this.title);
  final OrderRepository inner;
  final int status;
  final String title;

  @override
  Future<OrderPage> getOrders(
          {int page = 1, int pageSize = 20, OrderStatus? status}) =>
      inner.getOrders(page: page, pageSize: pageSize, status: status);
  @override
  Future<Order?> getOrder(String id) => inner.getOrder(id);
  @override
  Future<Order> changeStatus(String id, OrderStatus to, {String? note}) =>
      inner.changeStatus(id, to, note: note);
  @override
  Future<Order> submitOrder({
    required String customerId,
    required String customerName,
    required List<OrderLine> lines,
    required String idempotencyKey,
    String? note,
    int? expectedTotalKurus,
  }) {
    final req = RequestOptions(path: '/orders');
    throw DioException(
      requestOptions: req,
      type: DioExceptionType.badResponse,
      response: Response(
        requestOptions: req,
        statusCode: status,
        data: {'title': title},
      ),
    );
  }
}

void main() {
  for (final (code, message) in const [
    (409, 'Bu sipariş anahtarı başka bir siparişe ait.'),
    (400, 'Sepetteki bir ürün artık satışta değil.'),
  ]) {
    testWidgets('Sunucu $code dondurunce mesaj gorunur, sepet korunur',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final user = demoUser(UserRole.salesRep);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          ...signedInAs(UserRole.salesRep),
          orderRepositoryProvider.overrideWith((ref) => _RejectingRepository(
                FakeOrderRepository(currentUser: () => user),
                code,
                message,
              )),
        ],
        child: const App(),
      ));
      await tester.pumpAndSettle();
      await _searchFor(tester, 'nemlendirici');
      await tester.tap(find.text('Müşteri seç'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_customer));
      await tester.pumpAndSettle();
      await tester.tap(_addButtonOf(_cream));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sepet'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('$_customer için siparişi gönder'));
      await tester.tap(find.text('$_customer için siparişi gönder'));
      await tester.pumpAndSettle();

      expect(find.textContaining(message), findsOneWidget);
      expect(find.text(_cream), findsOneWidget);
      expect(find.text('Sepetiniz boş'), findsNothing);
    });
  }

  for (final (name, size) in const [
    ('telefon', Size(400, 860)),
    ('genis ekran', Size(1280, 900)),
  ]) {
    testWidgets('Musteri sec, sepete adet ekle, siparisi gonder ($name)',
        (tester) async {
      await _pumpApp(tester, size);
      await _searchFor(tester, 'nemlendirici');

      // Musteri secilmeden genel fiyat.
      expect(find.text('₺89,90 + KDV', findRichText: true), findsOneWidget);

      await tester.tap(find.text('Müşteri seç'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_customer));
      await tester.pumpAndSettle();

      // Musteriye ozel fiyat kartta gorunur.
      expect(find.text('₺75,00 + KDV', findRichText: true), findsOneWidget);

      // Her dokunus 1 adet ekler (koli ici 24 olsa da, D-044).
      await tester.tap(_addButtonOf(_cream));
      await tester.tap(_addButtonOf(_cream));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sepet'));
      await tester.pumpAndSettle();

      expect(find.text(_cream), findsOneWidget);
      expect(find.text('1 ürün · 2 adet'), findsOneWidget);
      // 2 x 75,00 = 150,00 ; KDV %20 = 30,00 ; toplam 180,00
      expect(find.text('₺150,00'), findsWidgets);
      expect(find.text('₺30,00'), findsOneWidget);
      expect(find.text('₺180,00'), findsOneWidget);

      await tester.ensureVisible(find.text('$_customer için siparişi gönder'));
      await tester.tap(find.text('$_customer için siparişi gönder'));
      await tester.pumpAndSettle();

      // Siparis detayina gecildi, sepet bosaldi.
      expect(find.text('Sipariş $_firstNumber'), findsOneWidget);
      expect(find.text('Sipariş $_firstNumber gönderildi'), findsOneWidget);
      expect(find.text('Gönderildi'), findsOneWidget);

      await tester.tap(find.text('Sepet'));
      await tester.pumpAndSettle();
      expect(find.text('Sepetiniz boş'), findsOneWidget);
    });
  }

  testWidgets('Sepette adet elle degistirilir', (tester) async {
    await _pumpApp(tester, const Size(1280, 900));
    await _searchFor(tester, 'nemlendirici');

    await tester.tap(_addButtonOf(_cream));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sepet'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.descendant(
        of: find.byType(Scaffold).last,
        matching: find.byType(TextField).first,
      ),
      '240',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.text('1 ürün · 240 adet'), findsOneWidget);
    // 240 x 89,90 = 21.576,00
    expect(find.text('₺21.576,00'), findsWidgets);
  });
}
