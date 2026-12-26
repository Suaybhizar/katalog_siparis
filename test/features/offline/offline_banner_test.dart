import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/network/connection_status.dart';
import 'package:katalog_siparis/core/theme/app_colors.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/offline/application/offline_sync.dart';
import 'package:katalog_siparis/features/offline/presentation/offline_banner.dart';
import 'package:material_ui/material_ui.dart';

final _now = DateTime.utc(2026, 12, 26, 10, 30);
const _phone = Size(400, 860);
const _narrow = Size(320, 640);

const _offlineWithDate = 'Çevrimdışı · fiyatlar 26.12.2026 13:00 tarihli';
const _offlineNoData = 'Çevrimdışı · cihazda katalog yok';

/// Esitleme durumu sabit; testte degismez.
class _FakeSync extends OfflineSyncController {
  _FakeSync(this.value);

  final OfflineSyncState value;

  @override
  OfflineSyncState build() => value;
}

/// Baglanti durumunu testten degistirilebilir.
class _FakeConnection extends ConnectionController {
  _FakeConnection(this.start);

  final bool start;

  @override
  bool build() => start;

  void setOnline(bool online) => state = online;
}

/// Sekmelerin altindaki bir ekran: icindeki metin kalmali.
class _Field extends StatefulWidget {
  const _Field();

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(controller: controller);
}

Future<ProviderContainer> pumpBanner(
  WidgetTester tester, {
  required bool online,
  required OfflineSyncState sync,
  Widget child = const Center(child: Text('İçerik')),
  Size size = _phone,
  double textScale = 1,
  bool supported = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      clockProvider.overrideWithValue(() => _now),
      offlineSyncProvider.overrideWith(() => _FakeSync(sync)),
      connectionProvider.overrideWith(() => _FakeConnection(online)),
    ],
    child: MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: OfflineBannerHost(child: child),
    ),
  ));
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
      tester.element(find.byType(OfflineBannerHost)));
}

Finder _materialOf(Color color) =>
    find.byWidgetPredicate((w) => w is Material && w.color == color);

void main() {
  final syncedAt = DateTime.utc(2026, 12, 26, 10);

  testWidgets('bağlıyken şerit görünmez', (tester) async {
    await pumpBanner(tester,
        online: true,
        sync: OfflineSyncState(supported: true, syncedAt: syncedAt));

    expect(find.textContaining('Çevrimdışı'), findsNothing);
    expect(find.text('Yeniden dene'), findsNothing);
    expect(find.text('İçerik'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('kopunca son fiyat tarihi Istanbul saatiyle yazılır',
      (tester) async {
    await pumpBanner(tester,
        online: false,
        sync: OfflineSyncState(supported: true, syncedAt: syncedAt));

    expect(find.text(_offlineWithDate), findsOneWidget);
    expect(find.text('Yeniden dene'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('kopuk ve hiç veri yoksa "cihazda katalog yok"', (tester) async {
    await pumpBanner(tester,
        online: false, sync: const OfflineSyncState(supported: true));

    expect(find.text(_offlineNoData), findsOneWidget);
    expect(find.textContaining('fiyatlar'), findsNothing);
  });

  testWidgets('yeni veri normal renkte, 7 günden eski veri errorContainer',
      (tester) async {
    await pumpBanner(tester,
        online: false,
        sync: OfflineSyncState(
            supported: true, syncedAt: _now.subtract(const Duration(days: 1))));
    expect(_materialOf(AppColors.plumSoft), findsOneWidget);
    expect(find.text('Çevrimdışı · fiyatlar 25.12.2026 13:30 tarihli'),
        findsOneWidget);
  });

  testWidgets('tam 7 gün eski veri hâlâ normal renkte', (tester) async {
    await pumpBanner(tester,
        online: false,
        sync: OfflineSyncState(
            supported: true, syncedAt: _now.subtract(const Duration(days: 7))));
    expect(_materialOf(AppColors.plumSoft), findsOneWidget);
  });

  testWidgets('7 günden eski veri errorContainer renginde', (tester) async {
    await pumpBanner(tester,
        online: false,
        sync: OfflineSyncState(
            supported: true, syncedAt: _now.subtract(const Duration(days: 8))));

    final error = Theme.of(tester.element(find.byType(OfflineBannerHost)))
        .colorScheme
        .errorContainer;
    expect(_materialOf(error), findsOneWidget);
    expect(_materialOf(AppColors.plumSoft), findsNothing);
    expect(find.text('Çevrimdışı · fiyatlar 18.12.2026 13:30 tarihli'),
        findsOneWidget);
  });

  testWidgets('desteklenmiyorsa (web) kopuk olsa da şerit yok', (tester) async {
    await pumpBanner(tester,
        online: false, sync: const OfflineSyncState(supported: false));

    expect(find.textContaining('Çevrimdışı'), findsNothing);
    expect(find.text('Yeniden dene'), findsNothing);
    expect(find.text('İçerik'), findsOneWidget);
  });

  testWidgets('şerit açılıp kapanınca alttaki ekranın durumu korunur',
      (tester) async {
    final container = await pumpBanner(tester,
        online: true,
        sync: OfflineSyncState(supported: true, syncedAt: syncedAt),
        child: const Material(child: _Field()));

    await tester.enterText(find.byType(TextField), 'merhaba');
    final stateBefore = tester.state<_FieldState>(find.byType(_Field));

    (container.read(connectionProvider.notifier) as _FakeConnection)
        .setOnline(false);
    await tester.pumpAndSettle();
    expect(find.text(_offlineWithDate), findsOneWidget);
    expect(tester.state<_FieldState>(find.byType(_Field)), same(stateBefore));
    expect(stateBefore.controller.text, 'merhaba');

    (container.read(connectionProvider.notifier) as _FakeConnection)
        .setOnline(true);
    await tester.pumpAndSettle();
    expect(find.textContaining('Çevrimdışı'), findsNothing);
    expect(tester.state<_FieldState>(find.byType(_Field)), same(stateBefore));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'merhaba',
    );
    expect(tester.takeException(), isNull);
  });

  for (final at in [null, syncedAt]) {
    testWidgets(
        '320 px ve 2.0 yazı ölçeğinde taşma yok (${at == null ? 'veri yok' : 'veri var'})',
        (tester) async {
      await pumpBanner(tester,
          online: false,
          size: _narrow,
          textScale: 2,
          sync: OfflineSyncState(supported: true, syncedAt: at),
          child: const Material(child: _Field()));

      expect(find.text('Yeniden dene'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
