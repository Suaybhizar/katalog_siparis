import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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

/// Ekleme isteklerini sayar; [gate] verilirse tamamlanana kadar bekletir.
class _CountingUserRepository extends FakeUserRepository {
  Completer<void>? gate;
  int creates = 0;

  @override
  Future<ManagedUser> createUser(
    UserDraft draft, {
    required String email,
    required String password,
  }) async {
    creates++;
    await gate?.future;
    return super.createUser(draft, email: email, password: password);
  }
}

GoRouter _router(String location) => GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/admin/users',
          builder: (_, __) => const UserListScreen(),
          routes: [
            GoRoute(
              path: 'new',
              builder: (_, __) => const UserFormScreen(),
            ),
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
  Size size = const Size(1200, 900),
  double textScale = 1,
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

/// Alanin içindeki metin girişi.
Finder _input(String label) =>
    find.descendant(of: _field(label), matching: find.byType(TextField));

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

Finder get _roleDropdown => find.byType(DropdownButtonFormField<UserRole>);

ManagedUser _user(FakeUserRepository repo, int id) =>
    repo.users.firstWhere((u) => u.id == id);

/// Yeni form icin gecerli alanlar (rol ve musteri disinda).
Future<void> _fillNew(WidgetTester tester,
    {String name = 'Yeni Personel',
    String email = 'yeni@katalog.local',
    String password = 'Gecici12345'}) async {
  await tester.enterText(_input('Ad soyad'), name);
  await tester.enterText(_input('E-posta'), email);
  await tester.enterText(_input('Yeni şifre'), password);
  await tester.pump();
}

void main() {
  testWidgets('Liste: başlık ve dört kullanıcı görünür', (tester) async {
    final repo = FakeUserRepository();
    await _pump(tester, location: '/admin/users', repo: repo);

    expect(find.text('Kullanıcılar'), findsOneWidget);
    expect(find.byKey(const ValueKey(1)), findsOneWidget);
    expect(find.byKey(const ValueKey(2)), findsOneWidget);
    expect(find.byKey(const ValueKey(3)), findsOneWidget);
    expect(find.byKey(const ValueKey(4)), findsOneWidget);
    expect(find.text('Sistem Yöneticisi'), findsOneWidget);
    expect(find.text('Örnek Bayi'), findsOneWidget);
    expect(
      find.textContaining('Bayi · Güzellik Dünyası Kozmetik'),
      findsOneWidget,
    );
  });

  testWidgets('Liste: rol filtresi Bayi yalnızca bayiyi gösterir',
      (tester) async {
    final repo = FakeUserRepository();
    await _pump(tester, location: '/admin/users', repo: repo);

    await _choose(
        tester, find.byType(DropdownButtonFormField<UserRole?>), 'Bayi');

    expect(find.byKey(const ValueKey(4)), findsOneWidget);
    expect(find.text('Örnek Bayi'), findsOneWidget);
    expect(find.text('Sistem Yöneticisi'), findsNothing);
    expect(find.text('Örnek Personel'), findsNothing);
  });

  testWidgets('Liste: durum filtresi Pasif boş sonuç gösterir', (tester) async {
    final repo = FakeUserRepository();
    await _pump(tester, location: '/admin/users', repo: repo);

    await _choose(tester, find.byType(DropdownButtonFormField<bool?>), 'Pasif');

    expect(find.text('Kullanıcı bulunamadı'), findsOneWidget);
  });

  testWidgets('Liste: pasif ve kilitli kullanıcılar etiketle görünür',
      (tester) async {
    final repo = FakeUserRepository();
    repo.users[1] = const ManagedUser(
      id: 2,
      email: 'personel@katalog.local',
      fullName: 'Örnek Personel',
      role: UserRole.staff,
      isActive: false,
      rowVersion: '1',
    );
    repo.users[2] = const ManagedUser(
      id: 3,
      email: 'satis@katalog.local',
      fullName: 'Örnek Satış Temsilcisi',
      role: UserRole.salesRep,
      isActive: true,
      isLockedOut: true,
      rowVersion: '1',
    );
    await _pump(tester, location: '/admin/users', repo: repo);

    expect(find.text('Pasif'), findsOneWidget);
    expect(find.text('Kilitli'), findsOneWidget);
  });

  testWidgets('Yeni kullanıcı: boş kayıt doğrulama hatalarını gösterir',
      (tester) async {
    final repo = FakeUserRepository();
    await _pump(tester, location: '/admin/users/new', repo: repo);

    await tester.tap(find.text('Kullanıcıyı ekle'));
    await tester.pumpAndSettle();

    expect(find.text('Ad soyad zorunludur.'), findsOneWidget);
    expect(find.text('E-posta zorunludur.'), findsOneWidget);
    expect(find.text('Rol seçilmelidir.'), findsOneWidget);
    expect(find.text('Şifre zorunludur.'), findsOneWidget);
    expect(repo.users.length, 4);
  });

  testWidgets(
      'Yeni kullanıcı: rol Bayi iken Müşteri alanı çıkar, Personel ile kaybolur',
      (tester) async {
    final repo = FakeUserRepository();
    await _pump(tester, location: '/admin/users/new', repo: repo);

    await _choose(tester, _roleDropdown, 'Bayi');
    expect(find.text('Müşteri'), findsOneWidget);

    await _fillNew(tester);
    await tester.tap(find.text('Kullanıcıyı ekle'));
    await tester.pumpAndSettle();

    expect(find.text('Bayi kullanıcısı bir müşteriye bağlanmalıdır.'),
        findsOneWidget);
    expect(repo.users.length, 4);

    await _choose(tester, _roleDropdown, 'Personel');
    expect(find.text('Müşteri'), findsNothing);
  });

  testWidgets('Yeni bayi: müşteri seçilip kullanıcı eklenir', (tester) async {
    final repo = FakeUserRepository();
    await _pump(tester, location: '/admin/users/new', repo: repo);

    await _fillNew(tester, name: 'Yeni Bayi', email: 'yeni.bayi@katalog.local');
    await _choose(tester, _roleDropdown, 'Bayi');

    await tester.tap(find.text('Müşteri'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
          of: find.byType(Dialog), matching: find.byType(TextField)),
      'Anadolu',
    );
    // Arama 300 ms bekler.
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Anadolu Ecza Deposu'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kullanıcıyı ekle'));
    await tester.pumpAndSettle();

    expect(repo.users.length, 5);
    final created = repo.users.last;
    expect(created.role, UserRole.dealer);
    expect(created.customer?.id, 'C003');
    expect(find.text('Kullanıcılar'), findsOneWidget);
    expect(find.text('Yeni Bayi'), findsOneWidget);
  });

  testWidgets('Yeni kullanıcı: kayıtlı e-posta alan hatası verir',
      (tester) async {
    final repo = FakeUserRepository();
    await _pump(tester, location: '/admin/users/new', repo: repo);

    await _fillNew(tester, email: 'admin@katalog.local');
    await _choose(tester, _roleDropdown, 'Personel');

    await tester.tap(find.text('Kullanıcıyı ekle'));
    await tester.pumpAndSettle();

    expect(find.text('Bu e-postayla kayıtlı bir kullanıcı zaten var.'),
        findsOneWidget);
    expect(repo.users.length, 4);
  });

  testWidgets(
      'Düzenleme: e-posta pasif; bayiden personele çevirince müşteri boşalır',
      (tester) async {
    final repo = FakeUserRepository();
    await _pump(tester, location: '/admin/users/4', repo: repo);

    final email = tester.widget<TextField>(find.descendant(
        of: _field('E-posta'), matching: find.byType(TextField)));
    expect(email.enabled, isFalse);

    await _choose(tester, _roleDropdown, 'Personel');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    final saved = _user(repo, 4);
    expect(saved.role, UserRole.staff);
    expect(saved.customer, isNull);
    expect(saved.email, 'bayi@katalog.local');
  });

  testWidgets('Kendi hesabı: aktif ve rol seçimi pasif, başkasında etkin',
      (tester) async {
    final repo = FakeUserRepository();
    await _pump(tester, location: '/admin/users/1', repo: repo);

    expect(
      tester
          .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Aktif'))
          .onChanged,
      isNull,
    );
    expect(
      tester.widget<DropdownButtonFormField<UserRole>>(_roleDropdown).onChanged,
      isNull,
    );
    expect(find.text('Kendi hesabınızı pasif yapamazsınız.'), findsOneWidget);

    await _pump(tester, location: '/admin/users/2', repo: repo);

    expect(
      tester
          .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Aktif'))
          .onChanged,
      isNotNull,
    );
    expect(
      tester.widget<DropdownButtonFormField<UserRole>>(_roleDropdown).onChanged,
      isNotNull,
    );
    expect(find.text('Kendi hesabınızı pasif yapamazsınız.'), findsNothing);
  });

  testWidgets('Şifre sıfırlama: kısa şifre hata verir, geçerli şifre kapatır',
      (tester) async {
    final repo = FakeUserRepository();
    await _pump(tester, location: '/admin/users/4', repo: repo);

    await tester.tap(find.text('Şifre sıfırla'));
    await tester.pumpAndSettle();

    final dialogInput = find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(EditableText));
    await tester.enterText(
      find.descendant(
          of: find.byType(AlertDialog), matching: find.byType(TextField)),
      'abc',
    );
    await tester.tap(find.text('Şifreyi değiştir'));
    await tester.pumpAndSettle();

    expect(find.text('Şifre en az 10 karakter olmalıdır.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.enterText(
      find.descendant(
          of: find.byType(AlertDialog), matching: find.byType(TextField)),
      'Gecici12345',
    );
    await tester.tap(find.text('Şifreyi değiştir'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Şifre değiştirildi.'), findsOneWidget);
    expect(_user(repo, 4).rowVersion, '2');
    expect(dialogInput, findsNothing);
  });

  testWidgets('Şifre alanı varsayılan gizli, Şifreyi göster ile açılır',
      (tester) async {
    final repo = FakeUserRepository();
    await _pump(tester, location: '/admin/users/4', repo: repo);

    await tester.tap(find.text('Şifre sıfırla'));
    await tester.pumpAndSettle();

    final editable = find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(EditableText));
    expect(tester.widget<EditableText>(editable).obscureText, isTrue);

    await tester.tap(find.byTooltip('Şifreyi göster'));
    await tester.pump();

    expect(tester.widget<EditableText>(editable).obscureText, isFalse);
  });

  testWidgets('Şifre sıfırlama kaydedilmemiş ad değişikliğini korur',
      (tester) async {
    final repo = FakeUserRepository();
    await _pump(tester, location: '/admin/users/4', repo: repo);

    await tester.enterText(_input('Ad soyad'), 'Değişmiş Ad');
    await tester.pump();

    await tester.tap(find.text('Şifre sıfırla'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
          of: find.byType(AlertDialog), matching: find.byType(TextField)),
      'Gecici12345',
    );
    await tester.tap(find.text('Şifreyi değiştir'));
    await tester.pumpAndSettle();

    expect(_fieldText(tester, 'Ad soyad'), 'Değişmiş Ad');

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(find.text('Kayıt değişmiş'), findsNothing);
    expect(_user(repo, 4).fullName, 'Değişmiş Ad');
    expect(find.text('Kullanıcılar'), findsOneWidget);
  });

  testWidgets(
      'Eski sürüm: 409 uyarısı ve güncel hali yükleme formu yeni adla kurar',
      (tester) async {
    final repo = FakeUserRepository();
    await _pump(tester, location: '/admin/users/4', repo: repo);

    // Form acikken kayit baska bir yerden degisir.
    final index = repo.users.indexWhere((u) => u.id == 4);
    repo.users[index] = const ManagedUser(
      id: 4,
      email: 'bayi@katalog.local',
      fullName: 'Yeni Ad',
      role: UserRole.dealer,
      customer: UserCustomer(id: 'C001', name: 'Güzellik Dünyası Kozmetik'),
      isActive: true,
      rowVersion: '2',
    );

    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();

    expect(find.text('Kayıt değişmiş'), findsOneWidget);
    expect(
      find.textContaining(
          'Kayıt başka bir işlemle değişti, lütfen tekrar deneyin.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Güncel hali yükle'));
    await tester.pumpAndSettle();

    expect(find.text('Kayıt değişmiş'), findsNothing);
    expect(_fieldText(tester, 'Ad soyad'), 'Yeni Ad');
  });

  testWidgets('Ekleme: iki hızlı dokunuş tek istek gönderir', (tester) async {
    final repo = _CountingUserRepository();
    await _pump(tester, location: '/admin/users/new', repo: repo);

    await _fillNew(tester);
    await _choose(tester, _roleDropdown, 'Personel');

    repo.gate = Completer<void>();
    await tester.tap(find.text('Kullanıcıyı ekle'));
    await tester.pump();
    await tester.tap(find.text('Kullanıcıyı ekle'));
    await tester.pump();

    expect(repo.creates, 1);

    repo.gate!.complete();
    await tester.pumpAndSettle();

    expect(repo.creates, 1);
    expect(repo.users.length, 5);
  });

  testWidgets('Dar ekran ve büyük yazı: taşma yok', (tester) async {
    const size = Size(320, 640);
    const scale = 2.0;

    final repo = FakeUserRepository();
    await _pump(tester,
        location: '/admin/users', repo: repo, size: size, textScale: scale);
    expect(tester.takeException(), isNull);

    await _pump(tester,
        location: '/admin/users/new', repo: repo, size: size, textScale: scale);
    await _choose(tester, _roleDropdown, 'Bayi');
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Müşteri'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Dialog), findsOneWidget);

    await _pump(tester,
        location: '/admin/users/4', repo: repo, size: size, textScale: scale);
    await tester.ensureVisible(find.text('Şifre sıfırla'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Şifre sıfırla'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}
