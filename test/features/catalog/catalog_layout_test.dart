import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/app.dart';
import 'package:katalog_siparis/core/text/turkish_text.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/catalog_search_field.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/category_filter.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/product_card.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';

import '../../helpers/auth_overrides.dart';

Future<void> _pumpApp(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
      overrides: signedInAs(UserRole.salesRep), child: const App()));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Telefonda kategori cipleri, kenar cubugu yok', (tester) async {
    await _pumpApp(tester, const Size(390, 844));

    expect(find.byType(CategoryPills), findsOneWidget);
    expect(find.byType(CategorySidebar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Genis ekranda kategori kenar cubugu gosterilir', (tester) async {
    await _pumpApp(tester, const Size(1440, 900));

    expect(find.byType(CategorySidebar), findsOneWidget);
    expect(find.byType(CategoryPills), findsNothing);
    expect(find.text('KATEGORİLER'), findsOneWidget);

    // Kenar cubugundan kategori secimi listeyi daraltir.
    await tester.tap(find.text('Makyaj').first);
    await tester.pumpAndSettle();
    expect(find.byType(ProductCard),
        findsNWidgets(7)); // ornek katalogda 7 makyaj urunu
  });

  testWidgets('Fiyata gore azalan siralama', (tester) async {
    await _pumpApp(tester, const Size(1440, 900));

    await tester.tap(find.text('Ada göre (A-Z)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fiyat: azalan').last);
    await tester.pumpAndSettle();

    final first =
        tester.widgetList<ProductCard>(find.byType(ProductCard)).first;
    expect(
        first.product.name, 'Güneş Spreyi SPF 30 200 ml'); // 189,90 en pahali
  });

  testWidgets('Dikey tablette (800 px) cipler var, kenar cubugu yok',
      (tester) async {
    await _pumpApp(tester, const Size(800, 1100));

    expect(find.byType(CategoryPills), findsOneWidget);
    expect(find.byType(CategorySidebar), findsNothing);
    expect(find.text('30 ürün'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Asagi kaydirinca sonraki sayfa yuklenir (sonsuz kaydirma)',
      (tester) async {
    await _pumpApp(tester, const Size(390, 844));

    // Ilk sayfa 20 urun; alfabede son urun ikinci sayfada.
    expect(find.text('Yüz Temizleme Jeli 200 ml'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Yüz Temizleme Jeli 200 ml'),
      400,
      // Dikey katalog listesi (kategori ciplerinin yatay listesi degil).
      scrollable: find
          .ancestor(
            of: find.byType(ProductCard).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Yüz Temizleme Jeli 200 ml'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Arama yazma durunca (300 ms) uygulanir', (tester) async {
    await _pumpApp(tester, const Size(1440, 900));
    expect(find.text('30 ürün'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'şampuan');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('30 ürün'), findsOneWidget, reason: 'henüz istek yok');

    await tester.pump(CatalogSearchField.debounce);
    await tester.pumpAndSettle();
    expect(find.text('2 ürün'), findsOneWidget);
    expect(find.byType(ProductCard), findsNWidgets(2));
  });

  testWidgets('Marka filtresi listeyi daraltir', (tester) async {
    await _pumpApp(tester, const Size(1440, 900));

    await tester.tap(find.byTooltip('Marka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Örnek Marka C').last);
    await tester.pumpAndSettle();

    expect(find.text('8 ürün'), findsOneWidget);
    final cards = tester.widgetList<ProductCard>(find.byType(ProductCard));
    expect(cards.every((c) => c.product.brand == 'Örnek Marka C'), isTrue);
  });

  test('Turkce alfabe sirasi', () {
    final names = ['Şampuan', 'Saç Kremi', 'Ruj', 'Ince', 'İnce', 'Çanta']
      ..sort(compareTurkish);
    expect(names, ['Çanta', 'Ince', 'İnce', 'Ruj', 'Saç Kremi', 'Şampuan']);
  });
}
