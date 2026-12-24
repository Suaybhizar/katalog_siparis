import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/application/product_admin_providers.dart';
import 'package:katalog_siparis/features/catalog/application/product_image_picker.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_data.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_store.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_admin_repository.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/domain/admin_product.dart';
import 'package:katalog_siparis/features/catalog/presentation/admin/product_admin_list_screen.dart';
import 'package:katalog_siparis/features/catalog/presentation/admin/product_form_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/auth_overrides.dart';

/// 1x1 piksel PNG (gecerli gorsel).
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfF'
  'cSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

/// Ekleme isteklerini sayar; [gate] verilirse tamamlanana kadar bekletir.
class _GatedAdminRepository extends FakeProductAdminRepository {
  _GatedAdminRepository(super.store);

  Completer<void>? gate;
  int creates = 0;

  @override
  Future<AdminProduct> createProduct(ProductDraft draft) async {
    creates++;
    await gate?.future;
    return super.createProduct(draft);
  }
}

/// Liste ve form; 'new' once tanimlanir.
GoRouter _router(String location) => GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/admin/products',
          builder: (_, __) => const ProductAdminListScreen(),
          routes: [
            GoRoute(
              path: 'new',
              builder: (_, __) => const ProductFormScreen(),
            ),
            GoRoute(
              path: ':id',
              builder: (_, state) => ProductFormScreen(
                productId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ],
        ),
      ],
    );

Future<void> _pump(
  WidgetTester tester, {
  required String location,
  required FakeCatalogStore store,
  FakeProductAdminRepository? adminRepo,
  Future<Uint8List?> Function()? pick,
  Size size = const Size(1200, 900),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = _router(location);
  addTearDown(router.dispose);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...signedOut(),
      productAdminRepositoryProvider.overrideWithValue(
        adminRepo ?? FakeProductAdminRepository(store),
      ),
      productRepositoryProvider.overrideWithValue(
        FakeProductRepository(store: store),
      ),
      productImagePickerProvider.overrideWithValue(pick ?? () async => null),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Finder _dropdown<T>(String label) => find.ancestor(
      of: find.text(label),
      matching: find.byType(DropdownButtonFormField<T>),
    );

String _fieldText(WidgetTester tester, String label) {
  final editable = find.descendant(
    of: _field(label),
    matching: find.byType(EditableText),
  );
  return tester.widget<EditableText>(editable).controller.text;
}

/// Acilir listeden secenegi secer (menude secenek en ustte cizilir: `last`).
Future<void> _choose(
    WidgetTester tester, Finder dropdown, String option) async {
  await tester.tap(dropdown);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

/// Gecerli yeni urun bilgileri (marka ve kategori dahil).
Future<void> _fillNew(
  WidgetTester tester, {
  String barcode = '12345678',
  String name = 'Test Ürün',
  String price = '89,90',
}) async {
  await tester.enterText(_field('Barkod'), barcode);
  await tester.enterText(_field('Ürün adı'), name);
  await _choose(tester, _dropdown<int?>('Marka'), 'Örnek Marka A');
  await _choose(tester, _dropdown<int?>('Kategori'), 'Cilt Bakımı');
  await tester.enterText(_field('Genel fiyat (KDV hariç)'), price);
  await tester.pump();
}

void main() {
  testWidgets('liste: Ürünler basligi, 30 urun ve arama sonucu',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, location: '/admin/products', store: store);

    expect(find.text('Ürünler'), findsOneWidget);
    expect(find.text('30 ürün'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'maskara');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(find.text('1 ürün'), findsOneWidget);
    expect(find.text('Maskara Hacim Veren'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('telefonda Filtrele alt sayfayi acar; Pasif secilince liste bos',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(
      tester,
      location: '/admin/products',
      store: store,
      size: const Size(400, 800),
    );

    expect(find.byTooltip('Filtrele'), findsOneWidget);
    await tester.tap(find.byTooltip('Filtrele'));
    await tester.pumpAndSettle();

    await _choose(tester, _dropdown<bool?>('Durum'), 'Pasif');
    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();

    expect(find.text('Ürün bulunamadı'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('genis ekranda filtreler dogrudan gorunur, Filtrele dugmesi yok',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, location: '/admin/products', store: store);

    expect(find.text('Durum'), findsOneWidget);
    expect(find.text('Marka'), findsOneWidget);
    expect(find.text('Kategori'), findsOneWidget);
    expect(find.byTooltip('Filtrele'), findsNothing);
  });

  testWidgets('pasif urun listede Pasif etiketiyle gorunur', (tester) async {
    final store = FakeCatalogStore()..products.first.isActive = false;
    await _pump(tester, location: '/admin/products', store: store);

    // Liste ada gore siralidir; urun ilk ekranda olmayabilir, aramayla getir.
    await tester.enterText(find.byType(TextField), 'Nemlendirici');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(find.text(store.products.first.name), findsOneWidget);
    expect(find.widgetWithText(Chip, 'Pasif'), findsOneWidget);
  });

  testWidgets('yeni urun: bos formda zorunlu alan hatalari gorunur',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, location: '/admin/products/new', store: store);

    await tester.tap(find.text('Ürünü ekle'));
    await tester.pumpAndSettle();

    expect(find.text('Barkod zorunludur.'), findsOneWidget);
    expect(find.text('Ürün adı zorunludur.'), findsOneWidget);
    expect(find.text('Marka seçilmelidir.'), findsOneWidget);
    expect(store.products, hasLength(30));
    expect(tester.takeException(), isNull);
  });

  testWidgets('yeni urun: gecerli bilgiler kaydedilir, duzenlemeye gecilir',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, location: '/admin/products/new', store: store);

    await _fillNew(tester);
    await tester.tap(find.text('Ürünü ekle'));
    await tester.pumpAndSettle();

    final created = store.products.firstWhere((p) => p.barcode == '12345678');
    expect(created.basePriceKurus, 8990);
    expect(created.name, 'Test Ürün');
    expect(
      find.text('Ürün eklendi. Şimdi görsel yükleyebilirsiniz.'),
      findsOneWidget,
    );
    expect(find.text('Görsel yükle'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('yeni urun: kayitli barkod alan hatasi olarak gorunur',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, location: '/admin/products/new', store: store);

    await _fillNew(tester, barcode: FakeCatalogData.barcodeOf(1));
    await tester.tap(find.text('Ürünü ekle'));
    await tester.pumpAndSettle();

    expect(
      find.text('Bu barkodla kayıtlı bir ürün zaten var.'),
      findsOneWidget,
    );
    expect(store.products, hasLength(30));
    expect(tester.takeException(), isNull);
  });

  testWidgets('duzenleme: barkod pasif, ad degisir ve listeye donulur',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, location: '/admin/products/1', store: store);

    final barcode = tester.widget<TextFormField>(_field('Barkod'));
    expect(barcode.enabled, isFalse);

    await tester.enterText(_field('Ürün adı'), 'Nemlendirici Yeni Ad');
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(store.products.first.name, 'Nemlendirici Yeni Ad');
    expect(find.text('Ürünler'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'eski surum: Kayıt değişmiş penceresi; Güncel hali yükle formu yeniler',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, location: '/admin/products/1', store: store);

    // Baska biri kaydi degistirdi (surum artti).
    store.products.first.version++;

    await tester.enterText(_field('Ürün adı'), 'Benim Degisikligim');
    await tester.pump();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(find.text('Kayıt değişmiş'), findsOneWidget);
    expect(store.products.first.name, 'Nemlendirici Yüz Kremi 50 ml');

    await tester.tap(find.text('Güncel hali yükle'));
    await tester.pumpAndSettle();

    expect(find.text('Kayıt değişmiş'), findsNothing);
    expect(
      _fieldText(tester, 'Ürün adı'),
      'Nemlendirici Yüz Kremi 50 ml',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'gorsel yukleme kaydedilmemis ad degisikligini korur ve 409 vermez',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(
      tester,
      location: '/admin/products/1',
      store: store,
      pick: () async => _png,
    );

    await tester.enterText(_field('Ürün adı'), 'Gorsel Oncesi Ad');
    await tester.pump();

    await tester.tap(find.text('Görsel yükle'));
    await tester.pumpAndSettle();

    expect(find.text('Görsel güncellendi'), findsOneWidget);
    expect(_fieldText(tester, 'Ürün adı'), 'Gorsel Oncesi Ad');

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(find.text('Kayıt değişmiş'), findsNothing);
    expect(store.products.first.name, 'Gorsel Oncesi Ad');
    expect(find.text('Ürünler'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('silme: Vazgeç silmez, Sil urunu siler ve listeye doner',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, location: '/admin/products/1', store: store);

    await tester.tap(find.byTooltip('Ürünü sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();

    expect(store.products.first.isDeleted, isFalse);
    expect(find.text('Ürünler'), findsNothing);

    await tester.tap(find.byTooltip('Ürünü sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
    await tester.pumpAndSettle();

    expect(store.products.first.isDeleted, isTrue);
    expect(find.text('Ürünler'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ürünü ekle iki hizli dokunusta tek istek gider', (tester) async {
    final store = FakeCatalogStore();
    final repo = _GatedAdminRepository(store)..gate = Completer<void>();
    await _pump(
      tester,
      location: '/admin/products/new',
      store: store,
      adminRepo: repo,
    );

    await _fillNew(tester);
    await tester.tap(find.text('Ürünü ekle'));
    await tester.pump();
    await tester.tap(find.text('Ürünü ekle'));
    await tester.pump();

    expect(repo.creates, 1);

    repo.gate!.complete();
    await tester.pumpAndSettle();

    expect(repo.creates, 1);
    expect(store.products, hasLength(31));
    expect(tester.takeException(), isNull);
  });

  testWidgets('320x640 ve yazi olcegi 2.0: liste tasmaz', (tester) async {
    final store = FakeCatalogStore();
    await _pump(
      tester,
      location: '/admin/products',
      store: store,
      size: const Size(320, 640),
      textScale: 2,
    );

    expect(find.text('Ürünler'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320x640 ve yazi olcegi 2.0: form tasmaz', (tester) async {
    final store = FakeCatalogStore();
    await _pump(
      tester,
      location: '/admin/products/1',
      store: store,
      size: const Size(320, 640),
      textScale: 2,
    );

    expect(find.text('Kaydet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
