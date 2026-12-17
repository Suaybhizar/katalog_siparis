import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/pricing/application/pricing_providers.dart';
import 'package:katalog_siparis/features/pricing/data/fake_pricing_repository.dart';
import 'package:katalog_siparis/features/pricing/domain/price_list.dart';
import 'package:katalog_siparis/features/pricing/presentation/price_list_form_screen.dart';
import 'package:katalog_siparis/features/pricing/presentation/price_list_items_screen.dart';
import 'package:katalog_siparis/features/pricing/presentation/price_list_list_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Gercek yollarla kurulan kucuk router (app_router ile ayni yollar).
GoRouter _router(String location) => GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/admin/price-lists',
          builder: (_, __) => const PriceListListScreen(),
        ),
        GoRoute(
          path: '/admin/price-lists/new',
          builder: (_, __) => const PriceListFormScreen(),
        ),
        GoRoute(
          path: '/admin/price-lists/:id',
          builder: (_, state) => PriceListItemsScreen(
            priceListId: int.parse(state.pathParameters['id']!),
          ),
        ),
        GoRoute(
          path: '/admin/price-lists/:id/edit',
          builder: (_, state) => PriceListFormScreen(
            priceListId: int.parse(state.pathParameters['id']!),
          ),
        ),
      ],
    );

class _Harness {
  _Harness(this.router, this.repo);

  final GoRouter router;
  final FakePricingRepository repo;

  String get path => router.routeInformationProvider.value.uri.path;
}

Future<_Harness> _pump(
  WidgetTester tester, {
  String location = '/admin/price-lists/new',
  Size size = const Size(800, 1200),
  FakePricingRepository? repo,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  repo ??= FakePricingRepository();
  final router = _router(location);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      pricingRepositoryProvider.overrideWithValue(repo),
      customerRepositoryProvider.overrideWithValue(FakeCustomerRepository()),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return _Harness(router, repo);
}

final _nameField = find.widgetWithText(TextFormField, 'Liste adı');

String _nameValue(WidgetTester tester) =>
    tester.widget<TextFormField>(_nameField).controller!.text;

Future<void> _enterName(WidgetTester tester, String text) async {
  await tester.enterText(_nameField, text);
  await tester.pump();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  group('yeni liste', () {
    testWidgets('bos ad ile kaydet: zorunlu uyarisi, kayit olusmaz',
        (tester) async {
      final h = await _pump(tester);

      await _tapText(tester, 'Listeyi ekle');

      expect(find.text('Fiyat listesi adı zorunludur.'), findsOneWidget);
      expect(h.path, '/admin/price-lists/new');
      final lists = await tester.runAsync(() => h.repo.getPriceLists());
      expect(lists!.length, 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('gecerli ad ile eklenir: bildirim ve /admin/price-lists/3',
        (tester) async {
      final h = await _pump(tester);

      await _enterName(tester, 'Yaz Kampanyası');
      await _tapText(tester, 'Listeyi ekle');

      expect(find.text('Fiyat listesi eklendi.'), findsOneWidget);
      expect(h.path, '/admin/price-lists/3');
      expect(find.byType(PriceListItemsScreen), findsOneWidget);

      final lists = await tester.runAsync(() => h.repo.getPriceLists());
      expect(lists!.any((l) => l.name == 'Yaz Kampanyası'), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'ayni ad (genel liste, buyuk/kucuk harf farkli) alan altinda hata verir',
        (tester) async {
      final h = await _pump(tester);

      await _enterName(tester, 'genel liste');
      await _tapText(tester, 'Listeyi ekle');

      expect(find.text('Bu adla bir fiyat listesi zaten var.'), findsOneWidget);
      expect(h.path, '/admin/price-lists/new');
      final lists = await tester.runAsync(() => h.repo.getPriceLists());
      expect(lists!.length, 2);
      expect(tester.takeException(), isNull);
    });
  });

  group('duzenleme', () {
    testWidgets('varsayilan liste (id 1): anahtar ve sil dugmesi devre disi',
        (tester) async {
      await _pump(tester, location: '/admin/price-lists/1/edit');

      expect(find.text('Genel Liste'), findsWidgets);

      final toggle = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
      expect(toggle.value, isTrue);
      expect(toggle.onChanged, isNull);

      final deleteButton = tester.widget<IconButton>(
        find.ancestor(
          of: find.byTooltip('Varsayılan liste silinemez'),
          matching: find.byType(IconButton),
        ),
      );
      expect(deleteButton.onPressed, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'musteriye atanmis Bayi (id 2) silinemez: 409 mesaji bildirimde, sayfada kalir',
        (tester) async {
      final h = await _pump(tester, location: '/admin/price-lists/2/edit');

      await tester.tap(find.byTooltip('Fiyat listesini sil'));
      await tester.pumpAndSettle();
      expect(find.text('Fiyat listesi silinsin mi?'), findsOneWidget);

      await _tapText(tester, 'Sil');

      expect(find.textContaining('2 müşteriye atanmış'), findsOneWidget);
      expect(h.path, '/admin/price-lists/2/edit');
      expect(find.byType(PriceListFormScreen), findsOneWidget);
      final still = await tester.runAsync(() => h.repo.getPriceList(2));
      expect(still!.name, 'Bayi');
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'eszamanlilik: baska kayit degistirdi -> Kayıt değişmiş; Güncel hali yükle formu yeniler',
        (tester) async {
      final h = await _pump(tester, location: '/admin/price-lists/2/edit');
      expect(_nameValue(tester), 'Bayi');

      // Form acikken baska bir oturum listeyi gunceller (rowVersion degisir).
      await tester.runAsync(() async {
        final before = await h.repo.getPriceList(2);
        await h.repo.updatePriceList(
          2,
          const PriceListDraft(name: 'Bayi Dış Güncelleme'),
          rowVersion: before.rowVersion,
        );
      });

      await _enterName(tester, 'Benim Değişikliğim');
      await _tapText(tester, 'Kaydet');

      expect(find.text('Kayıt değişmiş'), findsOneWidget);
      expect(
        find.textContaining('Kayıt başka bir işlemle değişti'),
        findsOneWidget,
      );

      await _tapText(tester, 'Güncel hali yükle');

      expect(find.text('Kayıt değişmiş'), findsNothing);
      expect(_nameValue(tester), 'Bayi Dış Güncelleme');
      expect(h.path, '/admin/price-lists/2/edit');
      expect(tester.takeException(), isNull);
    });

    testWidgets('son gecerli gun temizle dugmesi tarihi kaldirir',
        (tester) async {
      await _pump(
        tester,
        location: '/admin/price-lists/5/edit',
        repo: FakePricingRepository(lists: [
          FakePriceList(
            id: 5,
            name: 'Kampanya',
            prices: const {},
            validTo: DateTime.utc(2030, 1, 1),
          ),
        ]),
      );

      expect(find.byTooltip('Son geçerli gün temizle'), findsOneWidget);
      await tester.tap(find.byTooltip('Son geçerli gün temizle'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Son geçerli gün temizle'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  // Dar (telefon) ve genis ekran; her boyut kendi testinde.
  for (final size in const [Size(400, 800), Size(1280, 800)]) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('yeni liste formu $label boyutunda tasmaz', (tester) async {
      await _pump(tester, size: size);

      expect(find.text('Listeyi ekle'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('duzenleme formu Bayi $label boyutunda tasmaz', (tester) async {
      await _pump(tester, location: '/admin/price-lists/2/edit', size: size);

      expect(find.text('Kaydet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
