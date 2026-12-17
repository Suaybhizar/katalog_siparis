import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/domain/auth_session.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/customers/domain/customer.dart';
import 'package:katalog_siparis/features/customers/presentation/admin/customer_admin_list_screen.dart';
import 'package:katalog_siparis/features/customers/presentation/admin/customer_form_screen.dart';
import 'package:katalog_siparis/features/customers/presentation/widgets/customer_search_field.dart';
import 'package:material_ui/material_ui.dart';

const _admin = AppUser(
  id: 1,
  email: 'admin@test.local',
  fullName: 'Test Yönetici',
  role: UserRole.admin,
);

/// Gercek yollarla kurulan kucuk router: liste, yeni ve duzenleme.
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
      ],
    );

Future<GoRouter> _pump(
  WidgetTester tester, {
  String location = '/admin/customers',
  List<FakeCustomer>? customers,
  Size size = const Size(800, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = _router(location);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      currentUserProvider.overrideWithValue(_admin),
      customerRepositoryProvider.overrideWithValue(
        FakeCustomerRepository(customers: customers),
      ),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
  return router;
}

String _path(GoRouter router) => router.routeInformationProvider.value.uri.path;

void main() {
  final withInactive = [
    ...FakeCustomerRepository.sampleCustomers,
    const FakeCustomer(Customer(
      id: 'P001',
      code: 'P001',
      name: 'Pasif Müşteri Ltd',
      isActive: false,
    )),
  ];

  testWidgets('pasif dahil tum musteriler listelenir; pasifte Pasif cipi var',
      (tester) async {
    await _pump(tester, customers: withInactive);

    expect(find.text('Müşteriler'), findsOneWidget);
    expect(find.text('Güzellik Dünyası Kozmetik'), findsOneWidget);
    expect(find.text('Işıl Parfümeri'), findsOneWidget);
    expect(find.text('Pasif Müşteri Ltd'), findsOneWidget);

    // Yalnizca pasif musteri icin cip gorunur.
    expect(find.text('Pasif'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('satira dokunmak /admin/customers/{id} acar', (tester) async {
    final router = await _pump(tester, customers: withInactive);

    await tester.tap(find.text('Işıl Parfümeri'));
    await tester.pumpAndSettle();

    expect(_path(router), '/admin/customers/C002');
    expect(find.byType(CustomerFormScreen), findsOneWidget);
    expect(find.byType(CustomerAdminListScreen), findsNothing);
  });

  testWidgets('Yeni musteri dugmesi /admin/customers/new acar', (tester) async {
    final router = await _pump(tester, customers: withInactive);

    expect(find.text('Yeni müşteri'), findsOneWidget);
    await tester.tap(find.text('Yeni müşteri'));
    await tester.pumpAndSettle();

    expect(_path(router), '/admin/customers/new');
    expect(find.byType(CustomerFormScreen), findsOneWidget);
    expect(find.text('Yeni müşteri'), findsOneWidget); // form basligi
    expect(tester.takeException(), isNull);
  });

  testWidgets('arama debounce sonrasi listeyi suzer', (tester) async {
    await _pump(tester, customers: withInactive);

    await tester.enterText(find.byType(TextField), 'izmir');
    await tester.pump(CustomerSearchField.debounce);
    await tester.pumpAndSettle();

    expect(find.text('Işıl Parfümeri'), findsOneWidget);
    expect(find.text('Güzellik Dünyası Kozmetik'), findsNothing);
    expect(find.text('Pasif Müşteri Ltd'), findsNothing);
    expect(find.text('Pasif'), findsNothing);
  });

  testWidgets('arama pasif musteriyi de bulur (yonetim kapsami)',
      (tester) async {
    await _pump(tester, customers: withInactive);

    await tester.enterText(find.byType(TextField), 'pasif');
    await tester.pump(CustomerSearchField.debounce);
    await tester.pumpAndSettle();

    expect(find.text('Pasif Müşteri Ltd'), findsOneWidget);
    expect(find.text('Işıl Parfümeri'), findsNothing);
  });

  testWidgets('eslesme yoksa Müşteri bulunamadı gorunur', (tester) async {
    await _pump(tester, customers: withInactive);

    await tester.enterText(find.byType(TextField), 'zzzyyy');
    await tester.pump(CustomerSearchField.debounce);
    await tester.pumpAndSettle();

    expect(find.text('Müşteri bulunamadı'), findsOneWidget);
  });

  for (final size in const [Size(400, 800), Size(1280, 900)]) {
    testWidgets(
        'liste ${size.width.toInt()}x${size.height.toInt()} boyutunda tasmaz',
        (tester) async {
      await _pump(tester, customers: withInactive, size: size);

      expect(find.text('Pasif Müşteri Ltd'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
