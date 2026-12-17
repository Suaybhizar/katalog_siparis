import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:katalog_siparis/core/network/fake_problem.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/pricing/application/pricing_providers.dart';
import 'package:katalog_siparis/features/pricing/data/fake_pricing_repository.dart';
import 'package:katalog_siparis/features/pricing/domain/customer_price.dart';
import 'package:katalog_siparis/features/pricing/domain/price_list.dart';
import 'package:katalog_siparis/features/pricing/domain/pricing_repository.dart';
import 'package:katalog_siparis/features/pricing/presentation/customer_prices_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Gercek yolla kurulan kucuk router (app_router ile ayni yol).
GoRouter _router(String location) => GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/admin/customers/:id/prices',
          builder: (_, state) => CustomerPricesScreen(
            customerId: state.pathParameters['id']!,
          ),
        ),
      ],
    );

/// Ilk istek hata verir, sonrakiler normal calisir (Tekrar dene icin).
class _FlakyPricingRepository extends FakePricingRepository {
  int calls = 0;

  @override
  Future<PricingPage<CustomerPrice>> getCustomerPrices(
    String customerId, {
    String search = '',
    int page = 1,
    int pageSize = 30,
  }) async {
    calls++;
    if (calls == 1) {
      throw fakeProblem(500, 'Sunucu hatası.',
          path: '/customers/$customerId/prices');
    }
    return super.getCustomerPrices(
      customerId,
      search: search,
      page: page,
      pageSize: pageSize,
    );
  }
}

Future<void> _pump(
  WidgetTester tester, {
  String customerId = 'C001',
  Size size = const Size(800, 1200),
  PricingRepository? repo,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      pricingRepositoryProvider
          .overrideWithValue(repo ?? FakePricingRepository()),
      customerRepositoryProvider.overrideWithValue(FakeCustomerRepository()),
      productRepositoryProvider.overrideWithValue(FakeProductRepository()),
    ],
    child: MaterialApp.router(
      routerConfig: _router('/admin/customers/$customerId/prices'),
    ),
  ));
  await tester.pumpAndSettle();
}

Finder get _dialog => find.byType(AlertDialog);
Finder get _priceField =>
    find.widgetWithText(TextFormField, 'Fiyat (KDV hariç)');

Future<void> _tapText(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

const _nemlendirici = 'Nemlendirici Yüz Kremi 50 ml';
const _sampuan = 'Şampuan Onarıcı 400 ml';

void main() {
  testWidgets('C001: iki ozel fiyat, baslik, musteri adi ve fiyat kaynagi',
      (tester) async {
    await _pump(tester);

    expect(find.text('Özel fiyatlar'), findsOneWidget);
    expect(find.text('Güzellik Dünyası Kozmetik'), findsOneWidget);
    expect(find.text(_nemlendirici), findsOneWidget);
    expect(find.text(_sampuan), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(2));

    expect(find.text('₺75,00 + KDV'), findsOneWidget);
    expect(find.text('₺45,00 + KDV'), findsOneWidget);
    expect(
      find.textContaining(
          'Özel fiyat olmasa: ₺80,91 + KDV (müşterinin fiyat listesi)'),
      findsOneWidget,
    );
    expect(
      find.textContaining(
          'Özel fiyat olmasa: ₺49,41 + KDV (müşterinin fiyat listesi)'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('C004: ozel fiyat yok bos durumu gorunur', (tester) async {
    await _pump(tester, customerId: 'C004');

    expect(find.text('Özel fiyat yok'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('arama: 300 ms debounce sonrasi yalnizca eslesen kalir',
      (tester) async {
    await _pump(tester);

    await tester.enterText(find.byType(TextField), 'şampuan');
    await tester.pump(const Duration(milliseconds: 100));
    // Debounce dolmadan liste degismez.
    expect(find.text(_nemlendirici), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();

    expect(find.text(_sampuan), findsOneWidget);
    expect(find.text(_nemlendirici), findsNothing);
    expect(find.byType(ListTile), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('arama eslesme yoksa Ürün bulunamadı gorunur', (tester) async {
    await _pump(tester);

    await tester.enterText(find.byType(TextField), 'zzzyyy');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text('Ürün bulunamadı'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('yukleme hatasinda uyari gorunur; Tekrar dene listeyi yukler',
      (tester) async {
    final repo = _FlakyPricingRepository();
    await _pump(tester, repo: repo);

    expect(find.text('Özel fiyatlar yüklenemedi'), findsOneWidget);
    expect(find.text('Tekrar dene'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);

    await _tapText(tester, find.text('Tekrar dene'));

    expect(find.text('Özel fiyatlar yüklenemedi'), findsNothing);
    expect(find.text(_nemlendirici), findsOneWidget);
    expect(repo.calls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('satir: fiyat diyalogu acilir, 70 kaydedilir', (tester) async {
    await _pump(tester);

    await _tapText(tester, find.text(_sampuan));

    expect(_dialog, findsOneWidget);
    expect(find.textContaining('Temel fiyat'), findsNothing);
    expect(
      tester.widget<TextFormField>(_priceField).controller!.text,
      '45,00',
    );

    await tester.enterText(_priceField, '70');
    await tester.pump();
    await _tapText(tester, find.widgetWithText(FilledButton, 'Kaydet'));

    expect(find.text('Özel fiyat kaydedildi.'), findsOneWidget);
    expect(_dialog, findsNothing);
    expect(find.text('₺70,00 + KDV'), findsOneWidget);
    expect(find.text('₺45,00 + KDV'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Özel fiyatı sil: satir kaybolur, bildirim gorunur',
      (tester) async {
    await _pump(tester);

    await _tapText(tester, find.text(_nemlendirici));
    await _tapText(tester, find.text('Özel fiyatı sil'));

    expect(
      find.text('Özel fiyat silindi; ürün liste fiyatına döndü.'),
      findsOneWidget,
    );
    expect(find.text(_nemlendirici), findsNothing);
    expect(find.byType(ListTile), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Özel fiyat ekle: urun secilir, fiyat kaydedilir, satir gorunur',
      (tester) async {
    await _pump(tester);

    await _tapText(tester, find.text('Özel fiyat ekle'));
    expect(find.text('Ürün seç'), findsOneWidget);

    // Secici acikken tek TextField diyalogdaki arama alanidir.
    final pickerField = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(pickerField, 'ruj');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    await _tapText(tester, find.text('Ruj Mat Kırmızı'));

    expect(_dialog, findsOneWidget);
    expect(
      find.descendant(of: _dialog, matching: find.text('Ruj Mat Kırmızı')),
      findsOneWidget,
    );

    await tester.enterText(_priceField, '99,90');
    await tester.pump();
    await _tapText(tester, find.widgetWithText(FilledButton, 'Kaydet'));

    expect(find.text('Özel fiyat kaydedildi.'), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(3));
    expect(find.text('Ruj Mat Kırmızı'), findsOneWidget);
    expect(find.text('₺99,90 + KDV'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Dar (telefon) ve genis ekran; her boyut kendi testinde.
  for (final size in const [Size(400, 800), Size(1280, 800)]) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('ozel fiyatlar $label boyutunda tasmaz', (tester) async {
      await _pump(tester, size: size);

      expect(find.text('Özel fiyatlar'), findsOneWidget);
      expect(find.text(_nemlendirici), findsOneWidget);
      expect(find.text('Özel fiyat ekle'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
