import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:katalog_siparis/app.dart';
import 'package:katalog_siparis/core/router/app_router.dart';
import 'package:katalog_siparis/core/storage/token_storage.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/data/fake_auth_repository.dart';
import 'package:katalog_siparis/features/auth/domain/auth_session.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/auth/presentation/login_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/auth_overrides.dart';

const _phone = Size(400, 860);
const _wide = Size(1280, 900);

Future<void> _pump(WidgetTester tester, List<Override> overrides,
    {Size size = _wide}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
      // Her acilis temiz baslar; onceki kapsam yeniden kullanilmaz.
      key: UniqueKey(),
      overrides: overrides,
      child: const App()));
  await tester.pumpAndSettle();
}

GoRouter _router(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(App)))
        .read(appRouterProvider);

Future<void> _signIn(WidgetTester tester, String email, String password) async {
  await tester.enterText(find.widgetWithText(TextFormField, 'E-posta'), email);
  await tester.enterText(find.widgetWithText(TextFormField, 'Şifre'), password);
  await tester.tap(find.widgetWithText(FilledButton, 'Giriş yap'));
  await tester.pumpAndSettle();
}

/// Giris cevabini testin istedigi ana kadar bekletir.
class _SlowAuthRepository extends FakeAuthRepository {
  final gate = Completer<void>();

  @override
  Future<AuthSession> signIn(
      {required String email, required String password}) async {
    await gate.future;
    return super.signIn(email: email, password: password);
  }
}

void main() {
  for (final (name, size) in const [
    ('telefon', _phone),
    ('genis ekran', _wide)
  ]) {
    testWidgets(
        'Oturum yoksa giris ekrani acilir, giris sonrasi katalog ($name)',
        (tester) async {
      await _pump(tester, signedOut(), size: size);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('TOPTAN KATALOG'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _signIn(
          tester, 'satis@katalog.local', FakeAuthRepository.demoPassword);

      expect(find.byType(LoginScreen), findsNothing);
      expect(find.text('Katalog'), findsWidgets);
      expect(find.text('Müşteri seç'), findsOneWidget);
    });
  }

  testWidgets('Hatali sifrede mesaj gosterilir, giris ekraninda kalinir',
      (tester) async {
    await _pump(tester, signedOut());

    await _signIn(tester, 'admin@katalog.local', 'yanlis-sifre');

    expect(find.text('E-posta veya şifre hatalı.'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('Bos alanlar form icinde uyarilir', (tester) async {
    await _pump(tester, signedOut());

    await tester.tap(find.widgetWithText(FilledButton, 'Giriş yap'));
    await tester.pumpAndSettle();

    expect(find.text('E-posta zorunludur.'), findsOneWidget);
    expect(find.text('Şifre zorunludur.'), findsOneWidget);
  });

  testWidgets('Istek surerken buton kilitlenir (cift tiklama yok)',
      (tester) async {
    final repository = _SlowAuthRepository();
    await _pump(tester,
        [...signedOut(), authRepositoryProvider.overrideWithValue(repository)]);

    await tester.enterText(
        find.widgetWithText(TextFormField, 'E-posta'), 'admin@katalog.local');
    await tester.enterText(find.widgetWithText(TextFormField, 'Şifre'),
        FakeAuthRepository.demoPassword);
    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    repository.gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('Demo rol cipi bilgileri doldurur', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: signedOut(),
      child: const MaterialApp(home: LoginScreen(showDemoUsers: true)),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ActionChip, 'Bayi'));
    await tester.tap(find.widgetWithText(FilledButton, 'Giriş yap'));
    await tester.pumpAndSettle();

    // Yonlendirme router'in isi; burada demo bilgileriyle giris yapildi.
    final user =
        ProviderScope.containerOf(tester.element(find.byType(LoginScreen)))
            .read(currentUserProvider);
    expect(user?.role, UserRole.dealer);
  });

  testWidgets('Varsayilan modda demo kullanicilar gorunmez', (tester) async {
    await _pump(tester, signedOut());

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(ActionChip), findsNothing);
  });

  testWidgets('Girissiz derin baglanti giristen sonra hedefe doner',
      (tester) async {
    await _pump(tester, signedOut());
    _router(tester).go('/orders');
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);

    await _signIn(
        tester, 'personel@katalog.local', FakeAuthRepository.demoPassword);

    expect(_router(tester).routeInformationProvider.value.uri.path, '/orders');
  });

  testWidgets(
      'Bayi: sepet sekmesi ve sepete ekle var, musteri secimi yok; kendi fiyati gorunur',
      (tester) async {
    await _pump(tester, signedInAs(UserRole.dealer));

    expect(find.text('Sepet'), findsOneWidget);
    expect(find.text('Siparişler'), findsOneWidget);
    expect(find.text('Müşteri seç'), findsNothing);
    expect(find.byIcon(Icons.add_shopping_cart_rounded), findsWidgets);
    // Bayinin musterisi (C001, Bayi listesi) otomatik secilir:
    // "Çocuk Güneş Kremi" genel 164,00, bayi listesinde 147,60.
    expect(find.text('₺147,60 + KDV', findRichText: true), findsOneWidget);

    _router(tester).go('/cart');
    await tester.pumpAndSettle();
    expect(_router(tester).routeInformationProvider.value.uri.path, '/cart');

    _router(tester).go('/customers');
    await tester.pumpAndSettle();
    expect(_router(tester).routeInformationProvider.value.uri.path, '/');
  });

  testWidgets('Cikis yapinca giris ekrani acilir, kayitli oturum silinir',
      (tester) async {
    final storage = InMemoryTokenStorage(
        encodeSession(testSession(demoUser(UserRole.admin))));
    await _pump(tester, signedOut(storage));

    await tester.tap(find.byTooltip('Hesap'));
    await tester.pumpAndSettle();
    expect(find.text('Yönetici · admin@katalog.local'), findsOneWidget);
    await tester.tap(find.text('Çıkış yap'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(storage.value, isNull);
  });

  testWidgets('Baska kullanici girince onceki sepet kalmaz', (tester) async {
    await _pump(tester, signedInAs(UserRole.salesRep));
    await tester.tap(find.byIcon(Icons.add_shopping_cart_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('1'), findsWidgets); // sepet rozeti

    await tester.tap(find.byTooltip('Hesap'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Çıkış yap'));
    await tester.pumpAndSettle();
    await _signIn(
        tester, 'admin@katalog.local', FakeAuthRepository.demoPassword);

    await tester.tap(find.text('Sepet'));
    await tester.pumpAndSettle();
    expect(find.text('Sepetiniz boş'), findsOneWidget);
  });
}
