import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:katalog_siparis/core/formatting/istanbul_time.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/users/application/user_providers.dart';
import 'package:katalog_siparis/features/users/data/fake_user_repository.dart';
import 'package:katalog_siparis/features/users/domain/managed_user.dart';
import 'package:katalog_siparis/features/users/presentation/user_form_screen.dart';
import 'package:katalog_siparis/features/users/presentation/user_list_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/auth_overrides.dart';

const _phone = Size(400, 860);
const _wide = Size(1280, 900);
const _switchTitle = 'Sipariş durumunu değiştirebilir';
final _grantedWhen = DateTime.utc(2026, 12, 24, 9);

GoRouter _router(String location) => GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/admin/users',
          builder: (_, __) => const UserListScreen(),
          routes: [
            GoRoute(
              path: ':id',
              builder: (_, state) => UserFormScreen(
                userId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ],
        ),
      ],
    );

Future<void> _pump(
  WidgetTester tester, {
  required String location,
  required FakeUserRepository repo,
  Size size = _wide,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = _router(location);
  addTearDown(router.dispose);

  await tester.pumpWidget(ProviderScope(
    // Her acilis temiz baslar; onceki kapsam yeniden kullanilmaz.
    key: UniqueKey(),

    overrides: [
      ...signedInAs(UserRole.admin),
      userRepositoryProvider.overrideWithValue(repo),
      customerRepositoryProvider.overrideWithValue(FakeCustomerRepository()),
    ],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pumpAndSettle();
}

/// Kullaniciya izin verilmis gibi baslatir (sunucunun yazdigi biçimde).
void _grant(FakeUserRepository repo, int id, {UserRole? role}) {
  final i = repo.users.indexWhere((u) => u.id == id);
  final u = repo.users[i];
  repo.users[i] = ManagedUser(
    id: u.id,
    email: u.email,
    fullName: u.fullName,
    role: role ?? u.role,
    customer: u.customer,
    isActive: u.isActive,
    rowVersion: u.rowVersion,
    orderPermission: OrderPermission(
      grantedByName: 'Sistem Yöneticisi',
      grantedAt: _grantedWhen,
    ),
  );
}

ManagedUser _user(FakeUserRepository repo, int id) =>
    repo.users.firstWhere((u) => u.id == id);

Finder get _permissionSwitch =>
    find.widgetWithText(SwitchListTile, _switchTitle);

bool _switchValue(WidgetTester tester) =>
    tester.widget<SwitchListTile>(_permissionSwitch).value;

Future<void> _tapSwitch(WidgetTester tester) async {
  await tester.ensureVisible(_permissionSwitch);
  await tester.tap(_permissionSwitch);
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Kaydet'));
  await tester.tap(find.text('Kaydet'));
  await tester.pumpAndSettle();
}

/// Acilir listeden secenegi secer (menude secenek en ustte cizilir: `last`).
Future<void> _chooseRole(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.byType(DropdownButtonFormField<UserRole>));
  await tester.tap(find.byType(DropdownButtonFormField<UserRole>));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

String _grantedLine() =>
    'İzni veren: Sistem Yöneticisi · ${formatIstanbulDateTime(_grantedWhen)}';

void main() {
  for (final (name, size) in const [
    ('telefon', _phone),
    ('genis ekran', _wide),
  ]) {
    testWidgets('anahtar yalnizca Personel ve Temsilcide gorunur ($name)',
        (tester) async {
      for (final (id, visible) in const [
        (1, false), // Admin
        (2, true), // Personel
        (3, true), // Satis Temsilcisi
        (4, false), // Bayi
      ]) {
        await _pump(tester,
            location: '/admin/users/$id',
            repo: FakeUserRepository(),
            size: size);
        expect(_permissionSwitch, visible ? findsOneWidget : findsNothing,
            reason: 'kullanici $id');
        expect(tester.takeException(), isNull, reason: 'kullanici $id');
      }
    });

    testWidgets('izin acilir ve kaydedilir; veren adi ve tarih gorunur ($name)',
        (tester) async {
      final repo = FakeUserRepository();
      await _pump(tester, location: '/admin/users/2', repo: repo, size: size);

      expect(_switchValue(tester), isFalse);
      expect(find.textContaining('İzni veren'), findsNothing);
      await _tapSwitch(tester);
      expect(_switchValue(tester), isTrue);
      expect(find.textContaining(_grantedLine()), findsNothing,
          reason: 'yeni izinde veren henuz sunucuda yazilmadi');

      await _save(tester);

      final saved = _user(repo, 2);
      expect(saved.canChangeOrderStatus, isTrue);
      expect(saved.orderPermission!.grantedByName, 'Sistem Yöneticisi');
      expect(tester.takeException(), isNull);
    });

    testWidgets('izin kapatilip kaydedilince kayittan kalkar ($name)',
        (tester) async {
      final repo = FakeUserRepository();
      _grant(repo, 2);
      await _pump(tester, location: '/admin/users/2', repo: repo, size: size);

      expect(_switchValue(tester), isTrue);
      expect(find.textContaining(_grantedLine()), findsOneWidget);
      await _tapSwitch(tester);
      expect(_switchValue(tester), isFalse);
      await _save(tester);

      expect(_user(repo, 2).canChangeOrderStatus, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'rol degisince anahtar kapanir, ilk role donunce kayittaki gelir ($name)',
        (tester) async {
      final repo = FakeUserRepository();
      _grant(repo, 2);
      await _pump(tester, location: '/admin/users/2', repo: repo, size: size);
      expect(_switchValue(tester), isTrue);

      await _chooseRole(tester, UserRole.salesRep.label);
      expect(_permissionSwitch, findsOneWidget);
      expect(_switchValue(tester), isFalse);
      expect(find.textContaining('İzni veren'), findsNothing);

      await _chooseRole(tester, UserRole.staff.label);
      expect(_switchValue(tester), isTrue);
      expect(find.textContaining(_grantedLine()), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Bayiye donunce anahtar gider ($name)', (tester) async {
      final repo = FakeUserRepository();
      _grant(repo, 2);
      await _pump(tester, location: '/admin/users/2', repo: repo, size: size);

      await _chooseRole(tester, UserRole.dealer.label);
      expect(_permissionSwitch, findsNothing);
    });

    testWidgets('kaydedilen izin yeniden acilinca gorunur ($name)',
        (tester) async {
      final repo = FakeUserRepository();
      await _pump(tester, location: '/admin/users/3', repo: repo, size: size);
      await _tapSwitch(tester);
      await _save(tester);
      expect(_user(repo, 3).canChangeOrderStatus, isTrue);

      await _pump(tester, location: '/admin/users/3', repo: repo, size: size);
      expect(_switchValue(tester), isTrue);
      expect(
          find.textContaining('İzni veren: Sistem Yöneticisi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('listede izni olan kullanici isaretlenir', (tester) async {
    final repo = FakeUserRepository();
    _grant(repo, 2);
    await _pump(tester, location: '/admin/users', repo: repo);

    expect(find.textContaining('Sipariş durumu izni var'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
