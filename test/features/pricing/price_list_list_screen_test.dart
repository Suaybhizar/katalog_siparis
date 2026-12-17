import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:katalog_siparis/core/network/fake_problem.dart';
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
      ],
    );

Future<GoRouter> _pump(
  WidgetTester tester, {
  FakePricingRepository? repo,
  Size size = const Size(800, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = _router('/admin/price-lists');
  await tester.pumpWidget(ProviderScope(
    overrides: [
      pricingRepositoryProvider.overrideWithValue(
        repo ?? FakePricingRepository(),
      ),
      customerRepositoryProvider.overrideWithValue(FakeCustomerRepository()),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return router;
}

String _path(GoRouter router) => router.routeInformationProvider.value.uri.path;

/// Ilk yuklemede hata verir, sonrakinde gercek sahte veriyi dondurur.
class _FlakyPricingRepository extends FakePricingRepository {
  int calls = 0;

  @override
  Future<List<PriceList>> getPriceLists() async {
    calls++;
    if (calls == 1) {
      throw fakeProblem(500, 'Fiyat listeleri geçici olarak alınamadı.');
    }
    return super.getPriceLists();
  }
}

void main() {
  testWidgets('iki liste görünür; varsayılan önce ve Varsayılan etiketi',
      (tester) async {
    await _pump(tester);

    expect(find.text('Fiyat listeleri'), findsOneWidget);
    expect(find.text('Genel Liste'), findsOneWidget);
    expect(find.text('Bayi'), findsOneWidget);

    final genelY = tester.getTopLeft(find.text('Genel Liste')).dy;
    final bayiY = tester.getTopLeft(find.text('Bayi')).dy;
    expect(genelY, lessThan(bayiY));

    expect(find.text('Varsayılan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('alt yazı: ürün ve müşteri sayısı ile geçerlilik',
      (tester) async {
    await _pump(tester);

    expect(find.text('15 ürün · 2 müşteri · Süresiz'), findsOneWidget);
    expect(find.text('30 ürün · 0 müşteri · Süresiz'), findsOneWidget);
  });

  testWidgets('satıra dokunmak /admin/price-lists/2 (kalemler) açar',
      (tester) async {
    final router = await _pump(tester);

    await tester.tap(find.text('Bayi'));
    await tester.pumpAndSettle();

    expect(_path(router), '/admin/price-lists/2');
    expect(find.byType(PriceListItemsScreen), findsOneWidget);
    expect(find.byType(PriceListListScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Yeni liste dugmesi /admin/price-lists/new acar', (tester) async {
    final router = await _pump(tester);

    expect(find.text('Yeni liste'), findsOneWidget);
    await tester.tap(find.text('Yeni liste'));
    await tester.pumpAndSettle();

    expect(_path(router), '/admin/price-lists/new');
    expect(find.byType(PriceListFormScreen), findsOneWidget);
    expect(find.text('Yeni fiyat listesi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('yükleme hatasında Tekrar dene listeyi yeniden çeker',
      (tester) async {
    final repo = _FlakyPricingRepository();
    await _pump(tester, repo: repo);

    expect(find.text('Fiyat listeleri yüklenemedi'), findsOneWidget);
    expect(
      find.text('Fiyat listeleri geçici olarak alınamadı.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(find.text('Genel Liste'), findsOneWidget);
    expect(find.text('Bayi'), findsOneWidget);
    expect(repo.calls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hiç liste yoksa boş durum mesajı görünür', (tester) async {
    await _pump(tester, repo: FakePricingRepository(lists: <FakePriceList>[]));

    expect(find.text('Henüz fiyat listesi yok'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Dar (telefon) ve genis ekran; her boyut kendi testinde.
  for (final size in const [Size(400, 800), Size(1280, 800)]) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('liste $label boyutunda tasmaz', (tester) async {
      await _pump(tester, size: size);

      expect(find.text('Genel Liste'), findsOneWidget);
      expect(find.text('Bayi'), findsOneWidget);
      expect(find.text('Yeni liste'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
