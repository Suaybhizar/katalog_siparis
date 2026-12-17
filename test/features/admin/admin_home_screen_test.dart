import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:katalog_siparis/features/admin/presentation/admin_home_screen.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/auth/presentation/widgets/user_menu_button.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/auth_overrides.dart';

const _phone = Size(400, 800);
const _wide = Size(1280, 800);

/// Yonetim ekranini kok rota olarak acar; hedef rotalar metinle tanınır.
GoRouter _router({List<AdminSection>? sections}) => GoRouter(
      initialLocation: '/admin',
      routes: [
        GoRoute(
          path: '/admin',
          builder: (_, __) => AdminHomeScreen(
            sections: sections ?? adminSections,
          ),
        ),
        GoRoute(
          path: '/target',
          builder: (_, __) => const Scaffold(body: Text('Hedef ekran')),
        ),
      ],
    );

Future<GoRouter> _pump(
  WidgetTester tester, {
  Size size = _phone,
  double textScale = 1,
  List<AdminSection>? sections,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = _router(sections: sections);
  await tester.pumpWidget(ProviderScope(
    overrides: signedInAs(UserRole.admin),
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
  return router;
}

void main() {
  testWidgets('varsayilan bolumler gorunur; Yakinda bolumleri pasif',
      (tester) async {
    await _pump(tester);

    expect(find.text('Yönetim'), findsWidgets);
    expect(find.text('Müşteriler · Yakında'), findsOneWidget);
    expect(find.text('Fiyat listeleri · Yakında'), findsOneWidget);
    expect(find.byType(UserMenuButton), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('path\'i null bolum dokununca hicbir yere gitmez',
      (tester) async {
    final router = await _pump(tester);

    final inkWell = tester.widget<InkWell>(find.ancestor(
      of: find.text('Müşteriler · Yakında'),
      matching: find.byType(InkWell),
    ));
    expect(inkWell.onTap, isNull);

    await tester.tap(find.text('Müşteriler · Yakında'));
    await tester.pumpAndSettle();

    expect(router.routeInformationProvider.value.uri.path, '/admin');
    expect(find.byType(AdminHomeScreen), findsOneWidget);
    expect(find.text('Hedef ekran'), findsNothing);
  });

  testWidgets('path\'i olan bolum dokununca o adrese gider', (tester) async {
    final router = await _pump(tester, sections: const [
      AdminSection(
        title: 'Hedef bölüm',
        description: 'Test için hedef.',
        icon: Icons.settings_outlined,
        path: '/target',
      ),
    ]);

    expect(find.text('Hedef bölüm'), findsOneWidget);
    expect(find.text('Hedef bölüm · Yakında'), findsNothing);

    await tester.tap(find.text('Hedef bölüm'));
    await tester.pumpAndSettle();

    expect(router.routeInformationProvider.value.uri.path, '/target');
    expect(find.text('Hedef ekran'), findsOneWidget);
  });

  for (final size in const [_phone, _wide]) {
    testWidgets(
        'dar/geniş ekran ${size.width.toInt()}x${size.height.toInt()} taşma yok',
        (tester) async {
      await _pump(tester, size: size);

      expect(find.text('Müşteriler · Yakında'), findsOneWidget);
      expect(find.text('Fiyat listeleri · Yakında'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('buyuk yazi olceginde (2.0) taşma yok', (tester) async {
    await _pump(tester, textScale: 2);

    expect(find.text('Müşteriler · Yakında'), findsOneWidget);
    expect(find.text('Fiyat listeleri · Yakında'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('buyuk yazi olceginde (2.0) geniş ekranda taşma yok',
      (tester) async {
    await _pump(tester, size: _wide, textScale: 2);

    expect(find.text('Müşteriler · Yakında'), findsOneWidget);
    expect(find.text('Fiyat listeleri · Yakında'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
