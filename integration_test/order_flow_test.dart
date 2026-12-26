import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:katalog_siparis/app.dart';
import 'package:katalog_siparis/features/auth/data/fake_auth_repository.dart';
import 'package:katalog_siparis/features/catalog/presentation/scan/barcode_camera.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/catalog_search_field.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/product_card.dart';
import 'package:material_ui/material_ui.dart';

import '../test/helpers/auth_overrides.dart';

const _cream = 'Nemlendirici Yüz Kremi 50 ml';
const _creamBarcode = '8690000000012';
const _customer = 'Güzellik Dünyası Kozmetik';
final _firstNumber = 'SP-${DateTime.now().year}-000001';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Giris, katalog, sepet, siparis, liste ve detay', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...signedOut(),
        // Kamera izni penceresi testi durdurmasin; barkod elle girilir.
        barcodeCameraProvider.overrideWithValue(null),
      ],
      child: const App(),
    ));
    await tester.pumpAndSettle();

    // Giris (sahte modda demo Satis Temsilcisi).
    await tester.enterText(find.byType(TextField).at(0), 'satis@katalog.local');
    await tester.enterText(
        find.byType(TextField).at(1), FakeAuthRepository.demoPassword);
    await tester.tap(find.widgetWithText(FilledButton, 'Giriş yap'));
    await tester.pumpAndSettle();

    // Katalog: urunu ara, musteri sec, sepete ekle.
    await tester.enterText(find.byType(TextField).first, 'nemlendirici');
    await tester.pump(CatalogSearchField.debounce);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Müşteri seç'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_customer));
    await tester.pumpAndSettle();
    final add = find.descendant(
      of: find.widgetWithText(ProductCard, _cream),
      matching: find.byIcon(Icons.add_shopping_cart_rounded),
    );
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();

    // Barkod ekrani: ayni urunden bir adet daha.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Barkod gir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, _creamBarcode);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Sepette 1 adet var.'), findsOneWidget);
    await tester.tap(find.text('Sepete ekle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sepete git'));
    await tester.pumpAndSettle();
    expect(find.text('1 ürün · 2 adet'), findsOneWidget);

    // Sepet: siparisi gonder.
    final submit = find.text('$_customer için siparişi gönder');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Sipariş $_firstNumber'), findsOneWidget);

    // Siparisler listesi ve detay.
    await tester.tap(find.text('Siparişler'));
    await tester.pumpAndSettle();
    final row = find.textContaining(_firstNumber);
    expect(row, findsWidgets);
    await tester.tap(row.first);
    await tester.pumpAndSettle();
    expect(find.text('Sipariş $_firstNumber'), findsOneWidget);
    expect(find.text(_cream), findsWidgets);
  });
}
