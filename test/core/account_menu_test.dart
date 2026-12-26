import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/router/account_menu.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/offline/application/offline_sync.dart';
import 'package:katalog_siparis/features/orders/application/pending_order_providers.dart';
import 'package:katalog_siparis/features/orders/data/pending_order_store.dart';
import 'package:katalog_siparis/features/orders/domain/order_line.dart';
import 'package:katalog_siparis/features/orders/domain/pending_order.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/auth_overrides.dart';
import '../helpers/offline_overrides.dart';

/// Esitleme durumu sabit; menude yalnizca gosterim icin.
class _FakeSync extends OfflineSyncController {
  _FakeSync(this.value);

  final OfflineSyncState value;

  @override
  OfflineSyncState build() => value;
}

/// Bekleyen siparisler bellekte; silme sayilir, veritabanina gitmez.
class _Store extends PendingOrderStore {
  _Store(this.items) : super(memoryDatabase());

  final List<PendingOrder> items;
  int removed = 0;

  @override
  Future<List<PendingOrder>> list(int userId) async => items;

  @override
  Future<void> remove(String key) async {
    removed++;
  }
}

PendingOrder _order() => PendingOrder(
      idempotencyKey: 'k1',
      userId: 1,
      customerId: 'C001',
      customerName: 'Güzellik Dünyası Kozmetik',
      createdAt: DateTime.utc(2026, 12, 26, 9),
      lines: const [
        OrderLine(
          barcode: '8690000000011',
          productName: 'Nemlendirici Yüz Kremi 50 ml',
          quantity: 1,
          unitPriceKurus: 7500,
          vatRate: 20,
        ),
      ],
      expectedTotalKurus: 9000,
    );

Future<ProviderContainer> pumpMenu(
  WidgetTester tester, {
  required OfflineSyncState sync,
  required PendingOrderStore store,
}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...signedInAs(UserRole.dealer),
      offlineSyncProvider.overrideWith(() => _FakeSync(sync)),
      pendingOrderStoreProvider.overrideWithValue(store),
    ],
    child: MaterialApp(
      home: Scaffold(
        appBar: AppBar(actions: const [AccountMenuButton()]),
        body: const SizedBox(),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
      tester.element(find.byType(AccountMenuButton)));
}

Future<void> openMenu(WidgetTester tester) async {
  await tester.tap(find.byType(CircleAvatar));
  await tester.pumpAndSettle();
}

void main() {
  final syncedAt = DateTime.utc(2026, 12, 26, 10);

  testWidgets('desteklenmiyorsa (web) "Çevrimdışı veriyi güncelle" yok',
      (tester) async {
    await pumpMenu(tester,
        sync: const OfflineSyncState(supported: false),
        store: _Store(const []));
    await openMenu(tester);

    expect(find.text('Çıkış yap'), findsOneWidget);
    expect(find.text('Çevrimdışı veriyi güncelle'), findsNothing);
  });

  testWidgets('destekleniyorsa son indirme tarihi (Istanbul) gösterilir',
      (tester) async {
    await pumpMenu(tester,
        sync: OfflineSyncState(supported: true, syncedAt: syncedAt),
        store: _Store(const []));
    await openMenu(tester);

    expect(find.text('Çevrimdışı veriyi güncelle'), findsOneWidget);
    expect(find.text('Son: 26.12.2026 13:00'), findsOneWidget);
  });

  testWidgets('hiç indirilmediyse "Henüz indirilmedi"', (tester) async {
    await pumpMenu(tester,
        sync: const OfflineSyncState(supported: true),
        store: _Store(const []));
    await openMenu(tester);

    expect(find.text('Henüz indirilmedi'), findsOneWidget);
  });

  testWidgets('son deneme başarısızsa bu belirtilir', (tester) async {
    await pumpMenu(tester,
        sync: OfflineSyncState(
            supported: true, syncedAt: syncedAt, error: 'baglanti'),
        store: _Store(const []));
    await openMenu(tester);

    expect(find.text('Son: 26.12.2026 13:00 · son deneme başarısız'),
        findsOneWidget);
  });

  testWidgets('bekleyen sipariş yokken "Çıkış yap" doğrudan çıkarır',
      (tester) async {
    final store = _Store(const []);
    final container = await pumpMenu(tester,
        sync: const OfflineSyncState(supported: true), store: store);
    await openMenu(tester);

    await tester.tap(find.text('Çıkış yap'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(container.read(currentUserProvider), isNull);
  });

  testWidgets('bekleyen sipariş varken diyalog çıkar; Vazgeç oturumu korur',
      (tester) async {
    final store = _Store([_order()]);
    final container = await pumpMenu(tester,
        sync: const OfflineSyncState(supported: true), store: store);
    await openMenu(tester);

    await tester.tap(find.text('Çıkış yap'));
    await tester.pumpAndSettle();

    expect(find.text('Gönderilmemiş sipariş var'), findsOneWidget);
    expect(find.textContaining('1 sipariş henüz gönderilmedi'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Vazgeç'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(container.read(currentUserProvider), isNotNull);
    expect(store.removed, 0);
  });

  testWidgets('"Yine de çık" çıkarır; sipariş cihazda kalır (silinmez)',
      (tester) async {
    final store = _Store([_order()]);
    final container = await pumpMenu(tester,
        sync: const OfflineSyncState(supported: true), store: store);
    await openMenu(tester);

    await tester.tap(find.text('Çıkış yap'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yine de çık'));
    await tester.pumpAndSettle();

    expect(container.read(currentUserProvider), isNull);
    expect(store.removed, 0);
    expect(store.items, hasLength(1));
    expect(tester.takeException(), isNull);
  });
}
