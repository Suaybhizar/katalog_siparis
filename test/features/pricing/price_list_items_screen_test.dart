import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/pricing/application/pricing_providers.dart';
import 'package:katalog_siparis/features/pricing/data/fake_pricing_repository.dart';
import 'package:katalog_siparis/features/pricing/presentation/price_list_items_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Gercek yollarla kurulan kucuk router (app_router ile ayni yol).
GoRouter _router(String location) => GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/admin/price-lists/:id',
          builder: (_, state) => PriceListItemsScreen(
            priceListId: int.parse(state.pathParameters['id']!),
          ),
        ),
      ],
    );

/// Bayi (id 2): ilk 15 urun, C001 ve C003'e atanmis.
Future<void> _pump(
  WidgetTester tester, {
  int listId = 2,
  Size size = const Size(800, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      pricingRepositoryProvider.overrideWithValue(FakePricingRepository()),
      customerRepositoryProvider.overrideWithValue(FakeCustomerRepository()),
    ],
    child: MaterialApp.router(
      routerConfig: _router('/admin/price-lists/$listId'),
    ),
  ));
  await tester.pumpAndSettle();
}

/// Arama kutusu (ekranda tek TextField).
Finder get _searchField => find.byType(TextField);

/// Acik diyalogun icindeki metin alani ve dugmeleri.
Finder get _dialog => find.byType(AlertDialog);
Finder get _priceField =>
    find.widgetWithText(TextFormField, 'Fiyat (KDV hariç)');

Future<void> _tapText(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('kalemler listelenir: urun adi, temel fiyat ve ozet',
      (tester) async {
    await _pump(tester);

    expect(find.text('Bayi'), findsOneWidget);
    expect(find.textContaining('15 ürün · 2 müşteri'), findsOneWidget);
    expect(find.text('Nemlendirici Yüz Kremi 50 ml'), findsOneWidget);
    // Bayi fiyati: %10 indirimli (8990 -> 8091), temel fiyat ayri gorunur.
    expect(find.text('₺80,91 + KDV'), findsOneWidget);
    expect(find.textContaining('Temel fiyat: ₺89,90 + KDV'), findsOneWidget);
    expect(find.text('Ürün fiyatı ekle'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('arama: 300 ms debounce sonrasi yalnizca eslesenler kalir',
      (tester) async {
    await _pump(tester);

    await tester.enterText(_searchField, 'saç');
    await tester.pump(const Duration(milliseconds: 100));
    // Debounce dolmadan liste degismez.
    expect(find.text('Nemlendirici Yüz Kremi 50 ml'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();

    expect(find.text('Saç Kremi 350 ml'), findsOneWidget);
    expect(find.text('Nemlendirici Yüz Kremi 50 ml'), findsNothing);
    expect(find.byType(ListTile), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('arama eslesme yoksa Ürün bulunamadı gorunur', (tester) async {
    await _pump(tester);

    await tester.enterText(_searchField, 'zzzyyy');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('Ürün bulunamadı'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('satira dokunmak fiyat diyalogu acar; 12,5 kaydedilir',
      (tester) async {
    await _pump(tester);

    await _tapText(tester, find.text('Nemlendirici Yüz Kremi 50 ml'));

    expect(_dialog, findsOneWidget);
    expect(
      find.descendant(of: _dialog, matching: find.text('Listeden çıkar')),
      findsOneWidget,
    );
    // Mevcut fiyat alana yazili gelir.
    expect(tester.widget<TextFormField>(_priceField).controller!.text, '80,91');

    await tester.enterText(_priceField, '12,5');
    await tester.pump();
    await _tapText(tester, find.widgetWithText(FilledButton, 'Kaydet'));

    expect(find.text('Fiyat kaydedildi.'), findsOneWidget);
    expect(_dialog, findsNothing);
    expect(find.text('₺12,50 + KDV'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('gecersiz tutar (1,234) hata verir ve diyalog acik kalir',
      (tester) async {
    await _pump(tester);

    await _tapText(tester, find.text('Nemlendirici Yüz Kremi 50 ml'));
    await tester.enterText(_priceField, '1,234');
    await tester.pump();
    await _tapText(tester, find.widgetWithText(FilledButton, 'Kaydet'));

    expect(
      find.text('Geçerli bir tutar girin (ör. 1.234,56).'),
      findsOneWidget,
    );
    expect(_dialog, findsOneWidget);
    expect(find.text('Fiyat kaydedildi.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Listeden çıkar: urun listeden kalkar, sayi 14 olur',
      (tester) async {
    await _pump(tester);

    await _tapText(tester, find.text('Nemlendirici Yüz Kremi 50 ml'));
    await _tapText(tester, find.text('Listeden çıkar'));

    expect(
      find.text('Nemlendirici Yüz Kremi 50 ml listeden çıkarıldı.'),
      findsOneWidget,
    );
    expect(find.text('Nemlendirici Yüz Kremi 50 ml'), findsNothing);
    expect(find.textContaining('14 ürün · 2 müşteri'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Ürün fiyatı ekle: secici ile urun bulunur, fiyat kaydedilir, sayi 16 olur',
      (tester) async {
    await _pump(tester);

    await _tapText(tester, find.text('Ürün fiyatı ekle'));
    expect(find.text('Ürün seç'), findsOneWidget);

    // Secici acikken arama kutusu diyalogdaki alandir.
    final pickerField = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(pickerField, 'saç');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    // Bayi listesinde olmayan bir urun (Saç Maskesi, id 17).
    await _tapText(tester, find.text('Saç Maskesi Keratin 300 ml'));

    expect(_dialog, findsOneWidget);
    expect(
      find.descendant(
        of: _dialog,
        matching: find.text('Saç Maskesi Keratin 300 ml'),
      ),
      findsOneWidget,
    );

    await tester.enterText(_priceField, '99,90');
    await tester.pump();
    await _tapText(tester, find.widgetWithText(FilledButton, 'Kaydet'));

    expect(find.text('Fiyat kaydedildi.'), findsOneWidget);
    expect(find.textContaining('16 ürün · 2 müşteri'), findsOneWidget);

    await tester.dragUntilVisible(
      find.text('Saç Maskesi Keratin 300 ml'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    expect(find.text('₺99,90 + KDV'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Dar (telefon) ve genis ekran; her boyut kendi testinde.
  for (final size in const [Size(400, 800), Size(1280, 800)]) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('kalemler $label boyutunda tasmaz', (tester) async {
      await _pump(tester, size: size);

      // Liste alfabetik; dar ekranda ilk satirlar gorunur, gerisi kayar.
      expect(find.byType(ListTile), findsWidgets);
      expect(find.textContaining('Temel fiyat:'), findsWidgets);
      expect(find.text('Ürün fiyatı ekle'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
