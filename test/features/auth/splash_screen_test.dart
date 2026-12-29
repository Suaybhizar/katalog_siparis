import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/domain/auth_session.dart';
import 'package:katalog_siparis/features/auth/presentation/splash_screen.dart';
import 'package:material_ui/material_ui.dart';

int _builds = 0;

class _FailingAuth extends AuthController {
  @override
  Future<AuthSession?> build() async {
    _builds++;
    throw Exception('sunucu yok');
  }
}

void main() {
  for (final width in const [400.0, 1280.0]) {
    testWidgets('${width.toInt()} px: baglanti yoksa yeniden denenir',
        (tester) async {
      _builds = 0;
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [authControllerProvider.overrideWith(_FailingAuth.new)],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const SplashScreen(),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Oturum açılamadı'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(_builds, 2);
    });
  }
}
