import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/domain/auth_session.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/customers/domain/customer.dart';
import 'package:katalog_siparis/features/customers/domain/customer_detail.dart';
import 'package:katalog_siparis/features/customers/domain/customer_query.dart';
import 'package:katalog_siparis/features/customers/presentation/admin/customer_admin_list_screen.dart';
import 'package:katalog_siparis/features/customers/presentation/admin/customer_form_screen.dart';
import 'package:material_ui/material_ui.dart';

const _admin = AppUser(
  id: 1,
  email: 'admin@test.local',
  fullName: 'Test Yönetici',
  role: UserRole.admin,
);

/// Gercek yollarla kurulan kucuk router (liste, yeni, duzenleme).
GoRouter _router(String location) => GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/admin/customers',
          builder: (_, __) => const CustomerAdminListScreen(),
        ),
        GoRoute(
          path: '/admin/customers/new',
          builder: (_, __) => const CustomerFormScreen(),
        ),
        GoRoute(
          path: '/admin/customers/:id',
          builder: (_, state) =>
              CustomerFormScreen(customerId: state.pathParameters['id']!),
        ),
        // Ozel fiyat ekrani ayri test dosyasinda; burada yalnizca rota.
        GoRoute(
          path: '/admin/customers/:id/prices',
          builder: (_, __) => const Scaffold(body: Text('Özel fiyat ekranı')),
        ),
      ],
    );

class _Harness {
  _Harness(this.router, this.repo);

  final GoRouter router;
  final FakeCustomerRepository repo;

  String get path => router.routeInformationProvider.value.uri.path;
}

Future<_Harness> _pump(
  WidgetTester tester, {
  String location = '/admin/customers/new',
  Size size = const Size(800, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = FakeCustomerRepository();
  final router = _router(location);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      currentUserProvider.overrideWithValue(_admin),
      customerRepositoryProvider.overrideWithValue(repo),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return _Harness(router, repo);
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

String _value(WidgetTester tester, String label) =>
    tester.widget<TextFormField>(_field(label)).controller!.text;

Future<void> _enter(WidgetTester tester, String label, String text) async {
  await tester.enterText(_field(label), text);
  await tester.pump();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  group('yeni musteri', () {
    testWidgets('bos kod ve unvan ile yerel hatalar gorunur, kayit olusmaz',
        (tester) async {
      final h = await _pump(tester);

      await _tapText(tester, 'Müşteriyi ekle');

      expect(find.text('Müşteri kodu zorunludur.'), findsOneWidget);
      expect(find.text('Unvan zorunludur.'), findsOneWidget);
      expect(h.path, '/admin/customers/new');
      final all = await tester.runAsync(() => h.repo.getCustomers(
            const CustomerQuery(pageSize: CustomerQuery.maxPageSize),
          ));
      expect(all!.items.length, FakeCustomerRepository.sampleCustomers.length);
    });

    testWidgets('gecerli girisle eklenir, SnackBar gorunur, listeye donulur',
        (tester) async {
      final h = await _pump(tester);

      await _enter(tester, 'Müşteri kodu', 'C010');
      await _enter(tester, 'Unvan', 'Yeni Test Ltd');
      await _tapText(tester, 'Müşteriyi ekle');

      expect(find.text('Müşteri eklendi.'), findsOneWidget);
      expect(h.path, '/admin/customers');
      expect(find.byType(CustomerAdminListScreen), findsOneWidget);

      final all = await tester.runAsync(() => h.repo.getCustomers(
            const CustomerQuery(pageSize: CustomerQuery.maxPageSize),
          ));
      expect(all!.items.any((c) => c.code == 'C010'), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('9 haneli vergi no yerel hata gosterir, kayit olusmaz',
        (tester) async {
      final h = await _pump(tester);

      await _enter(tester, 'Müşteri kodu', 'C011');
      await _enter(tester, 'Unvan', 'Vergi Testi Ltd');
      await _enter(tester, 'Vergi no (VKN/TCKN)', '123456789');
      await _tapText(tester, 'Müşteriyi ekle');

      expect(
        find.text('Vergi numarası 10 (VKN) veya 11 (TCKN) haneli olmalıdır.'),
        findsOneWidget,
      );
      expect(h.path, '/admin/customers/new');
      final all = await tester.runAsync(() => h.repo.getCustomers(
            const CustomerQuery(pageSize: CustomerQuery.maxPageSize),
          ));
      expect(all!.items.any((c) => c.code == 'C011'), isFalse);
    });
  });

  group('duzenleme', () {
    testWidgets(
        'C003 alanlari dolu acilir; kod pasif, liste ve temsilci secili',
        (tester) async {
      await _pump(tester, location: '/admin/customers/C003');

      expect(find.text('Anadolu Ecza Deposu'), findsWidgets);
      expect(_value(tester, 'Unvan'), 'Anadolu Ecza Deposu');
      expect(_value(tester, 'Vergi no (VKN/TCKN)'), '3456789012');
      expect(_value(tester, 'Şehir'), 'Ankara');

      final codeField = tester.widget<TextFormField>(_field('Müşteri kodu'));
      expect(codeField.enabled, isFalse);
      expect(_value(tester, 'Müşteri kodu'), 'C003');

      expect(find.text('Bayi'), findsOneWidget);
      expect(find.text('Selin Temsilci'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('unvan degisince Kaydet kaydeder ve repo guncellenir',
        (tester) async {
      final h = await _pump(tester, location: '/admin/customers/C003');

      await _enter(tester, 'Unvan', 'Anadolu Ecza Deposu Ltd');
      await _tapText(tester, 'Kaydet');

      expect(find.text('Kaydedildi.'), findsOneWidget);
      expect(h.path, '/admin/customers');
      final saved = await tester.runAsync(() => h.repo.getCustomer('C003'));
      expect(saved!.name, 'Anadolu Ecza Deposu Ltd');
      expect(saved.rowVersion, '2');
    });

    testWidgets(
        'eszamanlilik: baskasi guncelledi -> Kayıt değişmiş; Güncel hali yükle formu yeniler',
        (tester) async {
      final h = await _pump(tester, location: '/admin/customers/C003');

      // Form acikken baska bir oturum ayni musteriyi gunceller (rowVersion 1 -> 2).
      await tester.runAsync(() => h.repo.updateCustomer(
            'C003',
            const CustomerDraft(
              code: 'C003',
              name: 'Dış Güncelleme Ltd',
              taxNumber: '3456789012',
              priceListId: 2,
              salesRepUserId: 7,
            ),
            rowVersion: '1',
          ));

      await _enter(tester, 'Unvan', 'Benim Değişikliğim Ltd');
      await _tapText(tester, 'Kaydet');

      expect(find.text('Kayıt değişmiş'), findsOneWidget);
      expect(find.textContaining('başka biri tarafından'), findsOneWidget);

      await _tapText(tester, 'Güncel hali yükle');

      expect(find.text('Kayıt değişmiş'), findsNothing);
      expect(_value(tester, 'Unvan'), 'Dış Güncelleme Ltd');
      expect(h.path, '/admin/customers/C003');
      expect(tester.takeException(), isNull);
    });

    testWidgets('C004 silinir: onay, Sil, SnackBar ve listeye donus',
        (tester) async {
      final h = await _pump(tester, location: '/admin/customers/C004');

      await tester.tap(find.byTooltip('Müşteriyi sil'));
      await tester.pumpAndSettle();
      expect(find.text('Müşteri silinsin mi?'), findsOneWidget);

      await _tapText(tester, 'Sil');

      expect(find.text('Müşteri silindi.'), findsOneWidget);
      expect(h.path, '/admin/customers');
      final all = await tester.runAsync(() => h.repo.getCustomers(
            const CustomerQuery(pageSize: CustomerQuery.maxPageSize),
          ));
      expect(all!.items.any((c) => c.id == 'C004'), isFalse);
    });

    testWidgets('C001 silinemez: 409 mesaji SnackBar ile, sayfada kalinir',
        (tester) async {
      final h = await _pump(tester, location: '/admin/customers/C001');

      await tester.tap(find.byTooltip('Müşteriyi sil'));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Sil');

      expect(find.textContaining('aktif bayi kullanıcısı'), findsOneWidget);
      expect(h.path, '/admin/customers/C001');
      expect(find.byType(CustomerFormScreen), findsOneWidget);
      final still = await tester.runAsync(() => h.repo.getCustomer('C001'));
      expect(still!.id, 'C001');
    });

    testWidgets('silme onayinda Vazgeç hiçbir sey yapmaz', (tester) async {
      final h = await _pump(tester, location: '/admin/customers/C004');

      await tester.tap(find.byTooltip('Müşteriyi sil'));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Vazgeç');

      expect(find.text('Müşteri silinsin mi?'), findsNothing);
      expect(find.text('Müşteri silindi.'), findsNothing);
      expect(h.path, '/admin/customers/C004');
      final still = await tester.runAsync(() => h.repo.getCustomer('C004'));
      expect(still!.id, 'C004');
    });

    testWidgets(
        'pasif temsilci (id 99) "(Pasif)" etiketiyle gorunur, form bozulmaz',
        (tester) async {
      final repo = FakeCustomerRepository(customers: [
        ...FakeCustomerRepository.sampleCustomers,
        const FakeCustomer(
          Customer(id: 'C009', code: 'C009', name: 'Temsilcili Ltd'),
          salesRepUserId: 99,
        ),
      ]);
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          currentUserProvider.overrideWithValue(_admin),
          customerRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp.router(
          routerConfig: _router('/admin/customers/C009'),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.textContaining('(Pasif)'), findsOneWidget);
      expect(find.text('Temsilcili Ltd'), findsWidgets);
      expect(tester.takeException(), isNull);

      await _tapText(tester, 'Kaydet');
      expect(find.text('Kaydedildi.'), findsOneWidget);
    });

    testWidgets('olmayan id icin Müşteri açılamadı ve Tekrar dene gorunur',
        (tester) async {
      await _pump(tester, location: '/admin/customers/YOK');

      expect(find.text('Müşteri açılamadı'), findsOneWidget);
      expect(find.text('Müşteri bulunamadı.'), findsOneWidget);
      expect(find.text('Tekrar dene'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  // Dar (telefon) ve genis ekran; her boyut kendi testinde (ayri pump).
  // Dar ekranda alanlar alt alta; dugme listenin sonunda, kaydirarak gelir.
  for (final size in const [Size(400, 800), Size(1280, 900)]) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('yeni musteri formu $label boyutunda tasmaz', (tester) async {
      await _pump(tester, location: '/admin/customers/new', size: size);
      await tester.dragUntilVisible(
        find.text('Müşteriyi ekle'),
        find.byType(ListView),
        const Offset(0, -200),
      );
      expect(find.text('Müşteriyi ekle'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('duzenleme formu C003 $label boyutunda tasmaz', (tester) async {
      await _pump(tester, location: '/admin/customers/C003', size: size);
      await tester.dragUntilVisible(
        find.text('Kaydet'),
        find.byType(ListView),
        const Offset(0, -200),
      );
      expect(find.text('Kaydet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  group('ozel fiyatlar', () {
    testWidgets('mevcut musteride satir gorunur ve /prices rotasina gider',
        (tester) async {
      final h = await _pump(tester, location: '/admin/customers/C001');

      await tester.dragUntilVisible(
        find.text('Özel fiyatlar'),
        find.byType(ListView),
        const Offset(0, -200),
      );
      expect(find.text('Özel fiyatlar'), findsOneWidget);

      await _tapText(tester, 'Özel fiyatlar');

      expect(h.path, '/admin/customers/C001/prices');
      expect(tester.takeException(), isNull);
    });

    testWidgets('yeni musteri formunda satir gorunmez', (tester) async {
      await _pump(tester);

      expect(find.text('Özel fiyatlar'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
