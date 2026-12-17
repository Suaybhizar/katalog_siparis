import 'package:dio/dio.dart';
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
import 'package:katalog_siparis/features/customers/domain/customer_repository.dart';
import 'package:katalog_siparis/features/customers/presentation/customer_select_screen.dart';
import 'package:katalog_siparis/features/customers/presentation/widgets/customer_search_field.dart';
import 'package:material_ui/material_ui.dart';

/// Test icin oturum: ekran yalnizca kullanici kimligine bakar, auth akisi
/// (secure storage) calistirilmaz.
const _admin = AppUser(
  id: 1,
  email: 'admin@test.local',
  fullName: 'Test Yönetici',
  role: UserRole.admin,
);

List<FakeCustomer> _many(int count) => [
      for (var i = 1; i <= count; i++)
        FakeCustomer(Customer(
          id: '$i',
          code: 'K${i.toString().padLeft(3, '0')}',
          name: 'Müşteri ${i.toString().padLeft(3, '0')}',
        )),
    ];

/// Hata firlatip sonra basarili donen repository (Tekrar dene icin).
class _FlakyCustomerRepository implements CustomerRepository {
  _FlakyCustomerRepository(this._inner);

  final FakeCustomerRepository _inner;
  bool fail = true;

  @override
  Future<CustomerPage> getCustomers(CustomerQuery query) async {
    if (fail) throw DioException(requestOptions: RequestOptions(path: '/'));
    return _inner.getCustomers(query);
  }

  // Secim ekrani bunlari kullanmaz; icteki sahte repository'ye yonlenir.
  @override
  Future<CustomerDetail> getCustomer(String id) => _inner.getCustomer(id);

  @override
  Future<CustomerDetail> createCustomer(CustomerDraft draft) =>
      _inner.createCustomer(draft);

  @override
  Future<CustomerDetail> updateCustomer(
    String id,
    CustomerDraft draft, {
    required String rowVersion,
  }) =>
      _inner.updateCustomer(id, draft, rowVersion: rowVersion);

  @override
  Future<void> deleteCustomer(String id) => _inner.deleteCustomer(id);

  @override
  Future<List<LookupOption>> getPriceListOptions() =>
      _inner.getPriceListOptions();

  @override
  Future<List<LookupOption>> getSalesRepOptions() =>
      _inner.getSalesRepOptions();
}

/// Ana sayfa: secim ekranini push ile acar, secili musteriyi gosterir.
class _HomeScreen extends ConsumerWidget {
  const _HomeScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedCustomerProvider);
    return Scaffold(
      body: Column(
        children: [
          Text('Seçili: ${selected?.name ?? 'yok'}'),
          ElevatedButton(
            onPressed: () => context.push('/customers'),
            child: const Text('Müşteri ekranını aç'),
          ),
        ],
      ),
    );
  }
}

Future<ProviderContainer> _pumpScreen(
  WidgetTester tester, {
  List<FakeCustomer>? customers,
  CustomerRepository? repository,
  Size size = const Size(800, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(overrides: [
    currentUserProvider.overrideWithValue(_admin),
    customerRepositoryProvider.overrideWithValue(
      repository ?? FakeCustomerRepository(customers: customers),
    ),
  ]);
  addTearDown(container.dispose);

  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, __) => const _HomeScreen()),
      GoRoute(
        path: '/customers',
        builder: (_, __) => const CustomerSelectScreen(),
      ),
    ],
  );

  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return container;
}

/// Ana sayfadan secim ekranini acar.
Future<void> _openSelection(WidgetTester tester) async {
  await tester.tap(find.text('Müşteri ekranını aç'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('ekran aciliyor ve Turkce baslik gorunuyor', (tester) async {
    await _pumpScreen(tester);
    await _openSelection(tester);

    expect(find.byType(CustomerSelectScreen), findsOneWidget);
    expect(find.text('Müşteri Seç'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('musteriler unvan, kod, sehir ve fiyat listesiyle listelenir',
      (tester) async {
    await _pumpScreen(tester,
        customers: FakeCustomerRepository.sampleCustomers);
    await _openSelection(tester);

    expect(find.text('Güzellik Dünyası Kozmetik'), findsOneWidget);
    expect(find.text('C001 · İstanbul · Bayi fiyat listesi'), findsOneWidget);
    expect(find.text('Işıl Parfümeri'), findsOneWidget);
    expect(find.text('C002 · İzmir'), findsOneWidget);
    expect(find.text('Çiçek Market'), findsOneWidget);
  });

  testWidgets(
      'arama debounce sonrasi listeyi suzer; temizle listeyi geri getirir',
      (tester) async {
    await _pumpScreen(tester,
        customers: FakeCustomerRepository.sampleCustomers);
    await _openSelection(tester);

    await tester.enterText(find.byType(TextField), 'izmir');
    await tester.pump(CustomerSearchField.debounce);
    await tester.pumpAndSettle();

    expect(find.text('Işıl Parfümeri'), findsOneWidget);
    expect(find.text('Güzellik Dünyası Kozmetik'), findsNothing);
    expect(find.text('Anadolu Ecza Deposu'), findsNothing);
    expect(find.text('Çiçek Market'), findsNothing);

    await tester.tap(find.byTooltip('Aramayı temizle'));
    await tester.pumpAndSettle();

    expect(find.text('Güzellik Dünyası Kozmetik'), findsOneWidget);
    expect(find.text('Işıl Parfümeri'), findsOneWidget);
    expect(find.text('Çiçek Market'), findsOneWidget);
  });

  testWidgets('musteriye dokunmak secer ve ekrani kapatir', (tester) async {
    final container = await _pumpScreen(tester,
        customers: FakeCustomerRepository.sampleCustomers);
    await _openSelection(tester);

    await tester.tap(find.text('Işıl Parfümeri'));
    await tester.pumpAndSettle();

    expect(container.read(selectedCustomerProvider)?.id, 'C002');
    expect(find.text('Müşteri Seç'), findsNothing);
    expect(find.text('Seçili: Işıl Parfümeri'), findsOneWidget);
  });

  testWidgets('seciliyken Seçimi kaldır gorunur ve secimi null yapar',
      (tester) async {
    final container = await _pumpScreen(tester,
        customers: FakeCustomerRepository.sampleCustomers);
    await _openSelection(tester);
    await tester.tap(find.text('Işıl Parfümeri'));
    await tester.pumpAndSettle();
    expect(container.read(selectedCustomerProvider), isNotNull);

    await _openSelection(tester);
    expect(find.text('Seçimi kaldır'), findsOneWidget);

    await tester.tap(find.text('Seçimi kaldır'));
    await tester.pumpAndSettle();

    expect(container.read(selectedCustomerProvider), isNull);
    expect(find.text('Seçili: yok'), findsOneWidget);
  });

  testWidgets('secim yokken Seçimi kaldır gorunmez', (tester) async {
    await _pumpScreen(tester,
        customers: FakeCustomerRepository.sampleCustomers);
    await _openSelection(tester);

    expect(find.text('Seçimi kaldır'), findsNothing);
  });

  testWidgets('pasif musteri secim listesinde gorunmez', (tester) async {
    await _pumpScreen(tester, customers: [
      ...FakeCustomerRepository.sampleCustomers,
      const FakeCustomer(Customer(
        id: 'P001',
        code: 'P001',
        name: 'Pasif Müşteri Ltd',
        isActive: false,
      )),
    ]);
    await _openSelection(tester);

    expect(find.text('Işıl Parfümeri'), findsOneWidget);
    expect(find.text('Pasif Müşteri Ltd'), findsNothing);
  });

  testWidgets(
      'yukleme hatasinda hata ve Tekrar dene gorunur; tekrar liste gelir',
      (tester) async {
    final repo = _FlakyCustomerRepository(FakeCustomerRepository(
        customers: FakeCustomerRepository.sampleCustomers));
    await _pumpScreen(tester, repository: repo);
    await _openSelection(tester);

    expect(find.text('Müşteriler yüklenemedi'), findsOneWidget);
    expect(find.text('Tekrar dene'), findsOneWidget);

    repo.fail = false;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(find.text('Müşteriler yüklenemedi'), findsNothing);
    expect(find.text('Işıl Parfümeri'), findsOneWidget);
  });

  testWidgets('sonsuz kaydirma: ilk sayfa 30, kaydirinca kalanlar yuklenir',
      (tester) async {
    await _pumpScreen(tester, customers: _many(45));
    await _openSelection(tester);

    expect(find.text('Müşteri 001'), findsOneWidget);
    expect(find.text('Müşteri 045'), findsNothing);

    final scrollable = find.descendant(
      of: find.byType(ListView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Müşteri 045'),
      300,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();

    expect(find.text('Müşteri 045'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(400, 800), Size(1280, 800)]) {
    testWidgets(
        'ekran ${size.width.toInt()}x${size.height.toInt()} boyutunda tasmaz',
        (tester) async {
      await _pumpScreen(tester,
          customers: FakeCustomerRepository.sampleCustomers, size: size);
      await _openSelection(tester);

      expect(find.text('Işıl Parfümeri'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
