import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_admin_providers.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_admin_repository.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_store.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/domain/catalog_admin_repository.dart';
import 'package:katalog_siparis/features/catalog/domain/catalog_filters.dart';
import 'package:katalog_siparis/features/catalog/presentation/admin/brand_category_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/auth_overrides.dart';

/// Ekleme isteklerini sayar; [gate] verilirse tamamlanana kadar bekletir.
class _CountingAdminRepository extends FakeCatalogAdminRepository {
  _CountingAdminRepository(super.store);

  Completer<void>? gate;
  int brandCreates = 0;

  @override
  Future<Brand> createBrand(String name) async {
    brandCreates++;
    await gate?.future;
    return super.createBrand(name);
  }
}

Future<void> _pump(
  WidgetTester tester, {
  required FakeCatalogStore store,
  CatalogAdminRepository? repo,
  Size size = const Size(400, 800),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...signedOut(),
      catalogAdminRepositoryProvider.overrideWithValue(
        repo ?? FakeCatalogAdminRepository(store),
      ),
      productRepositoryProvider.overrideWithValue(
        FakeProductRepository(store: store),
      ),
    ],
    child: MaterialApp(
      home: const BrandCategoryScreen(),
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

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'telefonda Markalar ve Kategoriler sekmeleri var; kategoriler listelenir',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, store: store);

    expect(find.text('Markalar'), findsOneWidget);
    expect(find.text('Kategoriler'), findsOneWidget);

    await _openTab(tester, 'Kategoriler');

    expect(find.text('5 kategori'), findsOneWidget);
    expect(find.text('Güneş Bakımı'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('genis ekranda 3 marka ve 5 kategori yan yana, sekme yok',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, store: store, size: const Size(1200, 900));

    expect(find.text('3 marka'), findsOneWidget);
    expect(find.text('5 kategori'), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('yeni marka: ad girilir, Ekle ile listeye eklenir',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, store: store);

    await tester.tap(find.text('Yeni marka'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('Marka adı'), 'Yeni Marka');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Ekle'));
    await tester.pumpAndSettle();

    expect(find.text('Yeni Marka'), findsOneWidget);
    expect(find.text('4 marka'), findsOneWidget);
    expect(find.text('Marka eklendi.'), findsOneWidget);
    expect(store.brands, hasLength(4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('bos adla Ekle: zorunlu alan hatasi, pencere acik kalir',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, store: store);

    await tester.tap(find.text('Yeni marka'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Ekle'));
    await tester.pumpAndSettle();

    expect(find.text('Marka adı zorunludur.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(store.brands, hasLength(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('ayni ad: alan hatasi, yazilan ad korunur; yeni adla eklenir',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, store: store);

    await tester.tap(find.text('Yeni marka'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('Marka adı'), 'örnek marka a');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Ekle'));
    await tester.pumpAndSettle();

    expect(find.text('Bu adla bir marka zaten var.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(_fieldText(tester, 'Marka adı'), 'örnek marka a');
    expect(store.brands, hasLength(3));

    await tester.enterText(_field('Marka adı'), 'Yeni Marka');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Ekle'));
    await tester.pumpAndSettle();

    expect(store.brands, hasLength(4));
    expect(find.text('Marka eklendi.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('kullanilan marka silinmez; mesaj pencerede gorunur',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, store: store);

    await tester.tap(find.text('Örnek Marka A'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Evet, sil'));
    await tester.pumpAndSettle();

    expect(find.textContaining('kullanılıyor'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(store.brands.any((b) => b.id == 1), isTrue);
    expect(store.brands, hasLength(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'silmede Vazgeç silmez; kullanilmayan marka Evet, sil ile silinir',
      (tester) async {
    final store = FakeCatalogStore()
      ..brands.add(const Brand(id: 99, name: 'Boş Marka', rowVersion: '1'));
    await _pump(tester, store: store);

    // Kullanilan marka: Vazgeç ile duzenlemeye donulur.
    await tester.tap(find.text('Örnek Marka A'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();

    expect(find.text('Bu marka silinsin mi? Bu işlem geri alınamaz.'),
        findsNothing);
    expect(find.widgetWithText(TextButton, 'Sil'), findsOneWidget);
    expect(store.brands, hasLength(4));

    // Pencereyi kapat.
    await tester.tap(find.widgetWithText(TextButton, 'Vazgeç'));
    await tester.pumpAndSettle();

    // Kullanilmayan marka.
    await tester.tap(find.text('Boş Marka'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Evet, sil'));
    await tester.pumpAndSettle();

    expect(store.brands.any((b) => b.id == 99), isFalse);
    expect(store.brands, hasLength(3));
    expect(find.text('Marka silindi.'), findsOneWidget);
    expect(find.text('3 marka'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('eski surum: Kayit degismis mesaji, listede yeni ad gorunur',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, store: store);

    await tester.tap(find.text('Örnek Marka A'));
    await tester.pumpAndSettle();

    // Baska biri markayi degistirdi (surum artti).
    store.brands[0] = const Brand(id: 1, name: 'Yeni Ad', rowVersion: '2');

    await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Bu kayıt başka bir işlemle değişti'),
        findsOneWidget);
    expect(find.text('Yeni Ad'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('alt kategori: ust kategori secilir ve parentId 1 gonderilir',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, store: store);
    await _openTab(tester, 'Kategoriler');

    await tester.tap(find.text('Yeni kategori'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('Kategori adı'), 'Nemli Bakım');
    await tester.pump();
    await _choose(tester, _dropdown<int?>('Üst kategori'), 'Cilt Bakımı');
    await tester.tap(find.widgetWithText(FilledButton, 'Ekle'));
    await tester.pumpAndSettle();

    final created = store.categories.firstWhere((c) => c.name == 'Nemli Bakım');
    expect(created.parentId, 1);
    expect(find.text('Kategori eklendi.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'kategori duzenlerken kendisi ve alt kategorisi ust kategori secenekleri arasinda yok',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, store: store);
    await _openTab(tester, 'Kategoriler');

    await tester.tap(find.text('Cilt Bakımı'));
    await tester.pumpAndSettle();
    await tester.tap(_dropdown<int?>('Üst kategori'));
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(DropdownMenuItem<int?>, 'Cilt Bakımı > Güneş Bakımı'),
      findsNothing,
    );
    expect(
      find.widgetWithText(DropdownMenuItem<int?>, 'Cilt Bakımı'),
      findsNothing,
    );
    expect(
      find.widgetWithText(DropdownMenuItem<int?>, 'Makyaj'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('ust kategori silinirse pencere cokmez, hata pencerede gorunur',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(tester, store: store);
    await _openTab(tester, 'Kategoriler');

    await tester.tap(find.text('Güneş Bakımı'));
    await tester.pumpAndSettle();

    // Ust kategori arka planda silindi.
    store.categories.removeWhere((c) => c.id == 1);

    await tester.tap(find.widgetWithText(FilledButton, 'Kaydet'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Üst kategori bulunamadı.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('Ekle hizli iki dokunusta tek istek gider', (tester) async {
    final store = FakeCatalogStore();
    final repo = _CountingAdminRepository(store)..gate = Completer<void>();
    await _pump(tester, store: store, repo: repo);

    await tester.tap(find.text('Yeni marka'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('Marka adı'), 'Hızlı Marka');
    await tester.pump();

    await tester.tap(find.widgetWithText(FilledButton, 'Ekle'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Ekle'));
    await tester.pump();

    expect(repo.brandCreates, 1);

    repo.gate!.complete();
    await tester.pumpAndSettle();

    expect(repo.brandCreates, 1);
    expect(store.brands, hasLength(4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('320x640 ve yazi olcegi 2.0: liste ve kategori penceresi tasmaz',
      (tester) async {
    final store = FakeCatalogStore();
    await _pump(
      tester,
      store: store,
      size: const Size(320, 640),
      textScale: 2,
    );

    expect(find.text('Markalar'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _openTab(tester, 'Kategoriler');
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Cilt Bakımı'));
    await tester.pumpAndSettle();

    expect(find.text('Kategori düzenle'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
