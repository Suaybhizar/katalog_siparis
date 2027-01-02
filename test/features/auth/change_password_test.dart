import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/app.dart';
import 'package:katalog_siparis/features/auth/application/account_providers.dart';
import 'package:katalog_siparis/features/auth/data/api_account_repository.dart';
import 'package:katalog_siparis/features/auth/data/fake_account_repository.dart';
import 'package:katalog_siparis/features/auth/data/fake_auth_repository.dart';
import 'package:katalog_siparis/features/auth/domain/account_repository.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/auth/presentation/change_password_screen.dart';
import 'package:katalog_siparis/core/network/fake_problem.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/auth_overrides.dart';

class _Repository implements AccountRepository {
  Object? error;
  final calls = <(String, String)>[];

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    calls.add((currentPassword, newPassword));
    if (error case final error?) throw error;
  }
}

Future<void> _open(WidgetTester tester, AccountRepository repo,
    {Size size = const Size(400, 860)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [
      ...signedInAs(UserRole.dealer),
      accountRepositoryProvider.overrideWithValue(repo),
    ],
    child: const App(),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(CircleAvatar).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Şifre değiştir'));
  await tester.pumpAndSettle();
}

Future<void> _submit(
    WidgetTester tester, String current, String next, String repeat) async {
  await tester.enterText(
      find.widgetWithText(TextFormField, 'Mevcut şifre'), current);
  await tester.enterText(
      find.widgetWithText(TextFormField, 'Yeni şifre'), next);
  await tester.enterText(
      find.widgetWithText(TextFormField, 'Yeni şifre (tekrar)'), repeat);
  await tester.tap(find.widgetWithText(FilledButton, 'Şifreyi değiştir'));
  await tester.pumpAndSettle();
}

void main() {
  for (final size in const [Size(400, 860), Size(1280, 900)]) {
    testWidgets('sifre degisir ve onceki ekrana donulur ($size)',
        (tester) async {
      final repo = _Repository();
      await _open(tester, repo, size: size);

      await _submit(
          tester, 'eski-sifre', 'yepyeni bir cümle', 'yepyeni bir cümle');

      expect(repo.calls, [('eski-sifre', 'yepyeni bir cümle')]);
      expect(find.byType(ChangePasswordScreen), findsNothing);
      expect(find.textContaining('Şifreniz değiştirildi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('kisa veya tekrari farkli sifre gonderilmez', (tester) async {
    final repo = _Repository();
    await _open(tester, repo);
    await _submit(tester, '', 'kisa', 'baska');

    expect(find.text('Mevcut şifre zorunludur.'), findsOneWidget);
    expect(find.text('Şifre en az 10 karakter olmalıdır.'), findsOneWidget);
    expect(find.text('Şifreler aynı değil.'), findsOneWidget);
    expect(repo.calls, isEmpty);
  });

  testWidgets('sunucunun alan hatasi alanin altinda, yazinca kalkar',
      (tester) async {
    final repo = _Repository()
      ..error = fakeProblem(400, 'Geçersiz', errors: {
        'CurrentPassword': ['Mevcut şifre hatalı.'],
      });
    await _open(tester, repo);
    await _submit(tester, 'yanlis', 'yepyeni bir cümle', 'yepyeni bir cümle');
    expect(find.text('Mevcut şifre hatalı.'), findsOneWidget);

    repo.error = null;
    await _submit(tester, 'dogru', 'yepyeni bir cümle', 'yepyeni bir cümle');
    expect(find.byType(ChangePasswordScreen), findsNothing);
  });

  testWidgets('cok fazla denemede (429) mesaj cikar', (tester) async {
    await _open(tester, _Repository()..error = fakeProblem(429, ''));
    await _submit(tester, 'x', 'yepyeni bir cümle', 'yepyeni bir cümle');
    expect(find.textContaining('Çok fazla deneme'), findsOneWidget);
  });

  test('API istegi', () async {
    RequestOptions? sent;
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
        sent = options;
        handler.resolve(Response(requestOptions: options, statusCode: 204));
      }));
    await ApiAccountRepository(dio)
        .changePassword(currentPassword: 'a', newPassword: 'b');
    expect((sent!.method, sent!.path), ('POST', '/auth/password'));
    expect(sent!.data, {'currentPassword': 'a', 'newPassword': 'b'});
  });

  test('sahte depo sunucuyla ayni kurali uygular', () async {
    const repo = FakeAccountRepository();
    await expectLater(
        repo.changePassword(currentPassword: 'x', newPassword: 'kisa'),
        throwsA(isA<DioException>()));
    await repo.changePassword(
        currentPassword: FakeAuthRepository.demoPassword,
        newPassword: 'yepyeni bir cümle');
  });
}
