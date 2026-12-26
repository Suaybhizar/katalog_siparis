import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/app.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_data.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/presentation/scan/barcode_camera.dart';
import 'package:katalog_siparis/features/catalog/presentation/scan/scan_screen.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/domain/customer.dart';
import 'package:katalog_siparis/features/orders/application/cart_controller.dart';
import 'package:katalog_siparis/features/orders/presentation/widgets/quantity_stepper.dart';
import 'package:katalog_siparis/features/orders/presentation/widgets/scan_add_panel.dart';

import '../../helpers/auth_overrides.dart';

const _phone = Size(400, 860);

final _cream = FakeCatalogData.barcodeOf(1); // genel 89,90; C001 ozel 75,00
const _creamName = 'Nemlendirici Yüz Kremi 50 ml';
const _customerName = 'Güzellik Dünyası Kozmetik';

/// Uygulamayi acar, katalogdaki barkod dugmesiyle tarama ekranina gider.
Future<void> _open(WidgetTester tester,
    {UserRole role = UserRole.salesRep}) async {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...signedInAs(role),
      // Web: kamera yok, barkod elle girilir.
      barcodeCameraProvider.overrideWithValue(null),
      productRepositoryProvider.overrideWithValue(FakeProductRepository()),
    ],
    child: const App(),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Barkod gir'));
  await tester.pumpAndSettle();
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(App)));

// Katalog arkada agacta kalir; sorgular tarama ekranina ve panele sinirlanir.
final _scan = find.byType(ScanScreen);
final _panel = find.byType(ScanAddPanel);

Finder _inScan(Finder finder) => find.descendant(of: _scan, matching: finder);

Finder _inPanel(Finder finder) => find.descendant(of: _panel, matching: finder);

Finder _manualField() => _inScan(find.byType(TextField)).first;

Finder _qtyField() => _inPanel(find.descendant(
    of: find.byType(QuantityStepper), matching: find.byType(TextField)));

Finder _addText() => _inPanel(find.text('Sepete ekle'));

Finder _price(String text) => _inScan(find.text(text, findRichText: true));

Future<void> _typeBarcode(WidgetTester tester, String code) async {
  await tester.enterText(_manualField(), code);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
}

Future<void> _tapAdd(WidgetTester tester) async {
  await tester.ensureVisible(_addText());
  await tester.tap(_addText());
  await tester.pumpAndSettle();
}

bool _addEnabled(WidgetTester tester) {
  final button = tester.widget<ButtonStyleButton>(find.ancestor(
    of: _addText(),
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  ));
  return button.onPressed != null;
}

void main() {
  testWidgets('Kart cikinca sepet degismez', (tester) async {
    await _open(tester);
    await _typeBarcode(tester, _cream);

    expect(_inScan(find.text(_creamName)), findsOneWidget);
    expect(_container(tester).read(cartProvider).isEmpty, isTrue);
    expect(_addText(), findsOneWidget);
    expect(
      _inPanel(find.text('Müşteri seçilmedi, genel fiyat gösteriliyor.')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets("'Sepete ekle' 1 adet ekler, karti kapatir, ekran acik kalir",
      (tester) async {
    await _open(tester);
    await _typeBarcode(tester, _cream);
    await _tapAdd(tester);

    expect(_container(tester).read(cartProvider).quantityOf(_cream), 1);
    expect(_inScan(find.text(_creamName)), findsNothing);
    expect(_scan, findsOneWidget);
    expect(find.text('$_creamName: 1 adet eklendi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("Adet 12 yazilip odak kapatilmadan 'Sepete ekle' sepette 12",
      (tester) async {
    await _open(tester);
    await _typeBarcode(tester, _cream);

    await tester.enterText(_qtyField(), '12');
    await tester.pump();
    await _tapAdd(tester);

    expect(_container(tester).read(cartProvider).quantityOf(_cream), 12);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sepetteki urunun ustune eklenir ve Sepette N adet var yazar',
      (tester) async {
    await _open(tester);
    final product = (await FakeProductRepository().getByBarcode(_cream))!;
    _container(tester).read(cartProvider.notifier).add(product, quantity: 3);
    await tester.pump();

    await _typeBarcode(tester, _cream);
    expect(_inPanel(find.text('Sepette 3 adet var.')), findsOneWidget);

    await _tapAdd(tester);
    expect(_container(tester).read(cartProvider).quantityOf(_cream), 4);
    expect(tester.takeException(), isNull);
  });

  testWidgets("Adet 0 veya bos iken 'Sepete ekle' kapali", (tester) async {
    await _open(tester);
    await _typeBarcode(tester, _cream);
    expect(_addEnabled(tester), isTrue);

    await tester.enterText(_qtyField(), '');
    await tester.pump();
    expect(_addEnabled(tester), isFalse);

    await tester.enterText(_qtyField(), '0');
    await tester.pump();
    expect(_addEnabled(tester), isFalse);

    await tester.enterText(_qtyField(), '3');
    await tester.pump();
    expect(_addEnabled(tester), isTrue);
    expect(tester.takeException(), isNull);
  });

  for (final role in const [
    UserRole.admin,
    UserRole.staff,
    UserRole.salesRep,
    UserRole.dealer,
  ]) {
    testWidgets("Rol ${role.name}: 'Sepete ekle' gorunur", (tester) async {
      await _open(tester, role: role);
      await _typeBarcode(tester, _cream);

      expect(_addText(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Musteri seciliyken musteri fiyati gosterilir ve o fiyatla girer',
      (tester) async {
    await _open(tester);
    // App acilisinda secili musteriyi sifirlar; secim ondan sonra yapilir.
    _container(tester).read(selectedCustomerProvider.notifier).state =
        const Customer(id: 'C001', code: 'C001', name: _customerName);
    await tester.pump();

    await _typeBarcode(tester, _cream);

    expect(_inPanel(find.text('$_customerName fiyatı')), findsOneWidget);
    expect(_price('₺75,00 + KDV'), findsOneWidget);

    await _tapAdd(tester);
    final line = _container(tester).read(cartProvider).items[_cream];
    expect(line?.quantity, 1);
    expect(line?.product.priceKurus, 7500);
    expect(tester.takeException(), isNull);
  });
}
