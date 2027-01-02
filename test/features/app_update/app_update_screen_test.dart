import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/app.dart';
import 'package:katalog_siparis/core/config/app_version.dart';
import 'package:katalog_siparis/features/app_update/application/update_controller.dart';
import 'package:katalog_siparis/features/app_update/domain/app_update.dart';
import 'package:katalog_siparis/features/app_update/domain/update_repository.dart';
import 'package:katalog_siparis/features/app_update/presentation/app_update_screen.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/auth/presentation/login_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/auth_overrides.dart';

const _newer = AppRelease(
  version: '9.1.0',
  buildNumber: appBuildNumber + 1,
  size: 3 * 1024 * 1024,
  notes: ['Rapor ekranı hızlandı'],
);

class _Repository implements UpdateRepository {
  _Repository({this.release = _newer, this.needsDownload = true});

  AppRelease? release;
  @override
  final bool needsDownload;

  Object? latestError;
  Object? downloadError;
  Object? installError;
  Completer<void>? gate;
  final calls = <String>[];

  @override
  Future<AppRelease?> latest() async {
    if (latestError case final error?) throw error;
    return release;
  }

  @override
  Future<String> download(
    AppRelease release, {
    required void Function(double progress) onProgress,
    required Future<void> cancelled,
  }) async {
    calls.add('download');
    if (downloadError case final error?) throw error;
    if (gate case final gate?) {
      onProgress(0.42);
      var stopped = false;
      await Future.any([gate.future, cancelled.then((_) => stopped = true)]);
      if (stopped) {
        calls.add('cancelled');
        throw const UpdateCancelled();
      }
    }
    return 'paket.apk';
  }

  @override
  Future<void> install(String path) async {
    calls.add('install $path');
    if (installError case final error?) throw error;
  }

  @override
  Future<void> openInstallSettings() async => calls.add('settings');
}

Future<void> _open(WidgetTester tester, _Repository repo,
    {Size size = const Size(400, 860)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [
      ...signedOut(),
      updateRepositoryProvider.overrideWithValue(repo),
    ],
    child: const App(),
  ));
  await tester.pumpAndSettle();
  final link = find.text('Sürüm $appVersionName · Uygulama güncelle');
  await tester.ensureVisible(link);
  await tester.tap(link);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

const _check = 'Güncellemeleri kontrol et';

void main() {
  for (final size in const [Size(400, 860), Size(1280, 900)]) {
    testWidgets('giris yapmadan acilir, yeni surum indirilip kurulur ($size)',
        (tester) async {
      final repo = _Repository();
      await _open(tester, repo, size: size);

      expect(find.byType(AppUpdateScreen), findsOneWidget);
      expect(find.text(appVersionName), findsOneWidget);
      expect(repo.calls, isEmpty);

      await _tap(tester, _check);
      expect(find.text('Yeni sürüm: 9.1.0 (3 MB)'), findsOneWidget);
      expect(find.text('• Rapor ekranı hızlandı'), findsOneWidget);

      await _tap(tester, 'İndir ve kur');
      expect(repo.calls, ['download', 'install paket.apk']);
      expect(find.textContaining('Sürüm 9.1.0 hazır'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('giris yapmis kullanici hesap menusunden acar', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...signedInAs(UserRole.dealer),
        updateRepositoryProvider.overrideWithValue(_Repository()),
      ],
      child: const App(),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CircleAvatar).first);
    await tester.pumpAndSettle();
    await _tap(tester, 'Uygulama güncelle');
    expect(find.byType(AppUpdateScreen), findsOneWidget);
  });

  testWidgets('ayni veya eski surumde guncel der', (tester) async {
    await _open(
        tester,
        _Repository(
            release: const AppRelease(
                version: appVersionName, buildNumber: appBuildNumber)));
    await _tap(tester, _check);
    expect(find.text('Uygulamanız güncel.'), findsOneWidget);
    expect(find.text('İndir ve kur'), findsNothing);
  });

  testWidgets('yayin yoksa soyler', (tester) async {
    await _open(tester, _Repository(release: null));
    await _tap(tester, _check);
    expect(find.text('Yayınlanmış bir güncelleme yok.'), findsOneWidget);
  });

  testWidgets('kontrol hatasinda mesaj cikar, yeniden denenir', (tester) async {
    final repo = _Repository()
      ..latestError = const UpdateException('Bağlantı yok.');
    await _open(tester, repo);
    await _tap(tester, _check);
    expect(find.text('Bağlantı yok.'), findsOneWidget);

    repo.latestError = null;
    await _tap(tester, _check);
    expect(find.text('Bağlantı yok.'), findsNothing);
    expect(find.text('İndir ve kur'), findsOneWidget);
  });

  testWidgets('indirme ilerler ve iptal edilir', (tester) async {
    final repo = _Repository()..gate = Completer<void>();
    await _open(tester, repo);
    await _tap(tester, _check);
    await _tap(tester, 'İndir ve kur');
    expect(find.text('Sürüm 9.1.0 indiriliyor: %42'), findsOneWidget);

    await _tap(tester, 'İptal');
    expect(repo.calls, ['download', 'cancelled']);
    expect(find.text('İndir ve kur'), findsOneWidget);
  });

  testWidgets('ekrandan cikinca indirme iptal olur, kurulum acilmaz',
      (tester) async {
    final repo = _Repository()..gate = Completer<void>();
    await _open(tester, repo);
    await _tap(tester, _check);
    await _tap(tester, 'İndir ve kur');

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(repo.calls, ['download', 'cancelled']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dogrulanamayan paket kurulmaz', (tester) async {
    final repo = _Repository()
      ..downloadError = const UpdateException('İndirilen dosya doğrulanamadı.');
    await _open(tester, repo);
    await _tap(tester, _check);
    await _tap(tester, 'İndir ve kur');
    expect(find.text('İndirilen dosya doğrulanamadı.'), findsOneWidget);
    expect(repo.calls, ['download']);
  });

  testWidgets('kurulum izni istenir, sonra yeniden indirmeden kurulur',
      (tester) async {
    final repo = _Repository()
      ..installError = const InstallPermissionRequired();
    await _open(tester, repo);
    await _tap(tester, _check);
    await _tap(tester, 'İndir ve kur');
    expect(find.textContaining('bir kez izin istiyor'), findsOneWidget);

    await _tap(tester, 'İzin ayarını aç');
    repo.installError = null;
    await _tap(tester, 'İzin verdim, kur');
    expect(repo.calls,
        ['download', 'install paket.apk', 'settings', 'install paket.apk']);
  });

  testWidgets('web: sayfa yenilenir', (tester) async {
    final repo = _Repository(
        needsDownload: false,
        release: const AppRelease(
            version: '9.1.0', buildNumber: appBuildNumber + 1));
    await _open(tester, repo);
    await _tap(tester, _check);
    expect(find.text('Yeni sürüm: 9.1.0'), findsOneWidget);
    await _tap(tester, 'Sayfayı yenile');
    expect(repo.calls, contains('install paket.apk'));
  });
}
