import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/app.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/catalog_search_field.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/product_card.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';

import '../../helpers/auth_overrides.dart';

const _cream = 'Nemlendirici Yüz Kremi 50 ml';
const _customer = 'Güzellik Dünyası Kozmetik';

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

void main() {
  for (final (name, size) in const [
    ('telefon', Size(400, 860)),
    ('genis ekran', Size(1280, 900)),
  ]) {
    testWidgets('Musteri sec, sepete koli ekle, siparisi gonder ($name)',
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

      // Iki koli ekle (koli ici 24 -> 48 adet).
      await tester.tap(_addButtonOf(_cream));
      await tester.tap(_addButtonOf(_cream));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sepet'));
      await tester.pumpAndSettle();

      expect(find.text(_cream), findsOneWidget);
      expect(find.text('koli · 48 adet'), findsOneWidget);
      // 48 x 75,00 = 3.600,00 ; KDV %20 = 720,00 ; toplam 4.320,00
      expect(find.text('₺3.600,00'), findsWidgets);
      expect(find.text('₺720,00'), findsOneWidget);
      expect(find.text('₺4.320,00'), findsOneWidget);

      await tester.ensureVisible(find.text('$_customer için siparişi gönder'));
      await tester.tap(find.text('$_customer için siparişi gönder'));
      await tester.pumpAndSettle();

      // Siparis detayina gecildi, sepet bosaldi.
      expect(find.textContaining(RegExp(r'Sipariş SP-\d{4}-000001')), findsOneWidget);
      expect(find.text('Gönderildi'), findsOneWidget);

      await tester.tap(find.text('Sepet'));
      await tester.pumpAndSettle();
      expect(find.text('Sepetiniz boş'), findsOneWidget);
    });
  }

  testWidgets('Sepette koli adedi elle degistirilir', (tester) async {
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
      '10',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.text('koli · 240 adet'), findsOneWidget);
    // 240 x 89,90 = 21.576,00
    expect(find.text('₺21.576,00'), findsWidgets);
  });
}
