import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/orders/application/pending_order_providers.dart';
import 'package:katalog_siparis/features/orders/domain/order_line.dart';
import 'package:katalog_siparis/features/orders/domain/pending_order.dart';
import 'package:katalog_siparis/features/orders/presentation/pending_orders_screen.dart';
import 'package:katalog_siparis/features/orders/presentation/widgets/pending_orders_tile.dart';
import 'package:material_ui/material_ui.dart';

const _phone = Size(400, 860);
const _narrow = Size(320, 640);

/// Toplam (KDV dahil): 2 x 75,00 + KDV = 180,00.
const _oldTotal = 'Toplam: ₺180,00';
const _oldTotalLabel = 'Eski toplam: ₺180,00';
const _newTotalLabel = 'Yeni toplam: ₺198,00';

PendingOrder _order({
  String key = 'k1',
  PendingOrderStatus status = PendingOrderStatus.waiting,
  bool maybeSent = false,
  String? message,
  int? serverTotalKurus,
}) =>
    PendingOrder(
      idempotencyKey: key,
      userId: 1,
      customerId: 'C001',
      customerName: 'Güzellik Dünyası Kozmetik',
      createdAt: DateTime.utc(2026, 12, 26, 9),
      lines: const [
        OrderLine(
          barcode: '8690000000011',
          productName: 'Nemlendirici Yüz Kremi 50 ml',
          unitsPerCase: 24,
          quantity: 2,
          unitPriceKurus: 7500,
          vatRate: 20,
        ),
      ],
      expectedTotalKurus: 18000,
      status: status,
      maybeSent: maybeSent,
      message: message,
      serverTotalKurus: serverTotalKurus,
    );

/// Gonderim ve karar islemlerini kaydeder; gercek kuyruga dokunmaz.
class FakeSender extends PendingOrderSender {
  FakeSender(this.sending);

  final bool sending;
  final approved = <PendingOrder>[];
  final deleted = <PendingOrder>[];

  @override
  PendingSendState build() => PendingSendState(sending: sending);

  @override
  Future<void> flush() async {}

  @override
  Future<void> approveNewTotal(PendingOrder order) async {
    approved.add(order);
  }

  @override
  Future<void> delete(PendingOrder order) async {
    deleted.add(order);
  }
}

TransitionBuilder _scale(double factor) => (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(factor)),
      child: child!,
    );

Future<FakeSender> pumpScreen(
  WidgetTester tester, {
  List<PendingOrder> orders = const [],
  bool sending = false,
  Size size = _phone,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      pendingOrdersProvider.overrideWith((ref) => Stream.value(orders)),
      pendingOrderSenderProvider.overrideWith(() => FakeSender(sending)),
    ],
    child: MaterialApp(
      builder: _scale(textScale),
      home: const PendingOrdersScreen(),
    ),
  ));
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
          tester.element(find.byType(PendingOrdersScreen)))
      .read(pendingOrderSenderProvider.notifier) as FakeSender;
}

Finder _outlined(String text) => find.widgetWithText(OutlinedButton, text);
Finder _filled(String text) => find.widgetWithText(FilledButton, text);

void main() {
  testWidgets('bekleyen sipariş yoksa boş durum ve siparişlere dönüş',
      (tester) async {
    await pumpScreen(tester);

    expect(find.text('Bekleyen siparişler'), findsOneWidget);
    expect(find.text('Bekleyen sipariş yok'), findsOneWidget);
    expect(find.text('Siparişlere dön'), findsOneWidget);
    expect(find.text('Şimdi gönder'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bekleyen sipariş: Sil var, bağlantı bekleme metni ve toplam',
      (tester) async {
    await pumpScreen(tester, orders: [_order()]);

    expect(find.text('2 × Nemlendirici Yüz Kremi 50 ml'), findsOneWidget);
    expect(find.text(_oldTotal), findsOneWidget);
    expect(find.text('Bağlantı gelince gönderilecek.'), findsOneWidget);
    expect(_outlined('Sil'), findsOneWidget);
    expect(find.text('Şimdi gönder'), findsOneWidget);
  });

  testWidgets('gönderilmiş olabilen sipariş silinemez ve uyarılır',
      (tester) async {
    await pumpScreen(tester, orders: [_order(maybeSent: true)]);

    expect(find.text('Sil'), findsNothing);
    expect(find.textContaining('ulaşmış olabilir'), findsOneWidget);
  });

  testWidgets('fiyat değişince eski ve yeni toplam; onay yeni toplamla gider',
      (tester) async {
    final sender = await pumpScreen(tester, orders: [
      _order(
        status: PendingOrderStatus.priceChanged,
        serverTotalKurus: 19800,
      ),
    ]);

    expect(find.text('Fiyatlar değişti, onayınız gerekiyor.'), findsOneWidget);
    expect(find.text(_oldTotalLabel), findsOneWidget);
    expect(find.text(_newTotalLabel), findsOneWidget);
    expect(sender.approved, isEmpty);

    await tester.tap(_filled('Yeni fiyatla gönder'));
    await tester.pumpAndSettle();

    expect(sender.approved.map((o) => o.idempotencyKey), ['k1']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reddedilen sipariş: sunucu mesajı ve Sepete al', (tester) async {
    await pumpScreen(tester, orders: [
      _order(
        status: PendingOrderStatus.rejected,
        message: 'Ürün satışta değil.',
      ),
    ]);

    expect(find.text('Gönderilemedi: Ürün satışta değil.'), findsOneWidget);
    expect(_filled('Sepete al'), findsOneWidget);
    expect(_outlined('Sil'), findsOneWidget);
  });

  testWidgets('Sil onay ister: Vazgeç silmez, onay siler', (tester) async {
    final sender = await pumpScreen(tester, orders: [_order()]);

    await tester.tap(_outlined('Sil'));
    await tester.pumpAndSettle();
    expect(find.text('Siparişi sil'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Vazgeç'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(sender.deleted, isEmpty);

    await tester.tap(_outlined('Sil'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Sil'),
    ));
    await tester.pumpAndSettle();

    expect(sender.deleted.map((o) => o.idempotencyKey), ['k1']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('gönderim sürerken düğmeler kapalı', (tester) async {
    await pumpScreen(tester, orders: [_order()], sending: true);

    expect(find.text('Gönderiliyor…'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.byWidgetPredicate((w) => w is TextButton))
          .onPressed,
      isNull,
    );
    expect(tester.widget<OutlinedButton>(_outlined('Sil')).onPressed, isNull);
  });

  testWidgets('gönderim sürerken fiyat onayı düğmesi kapalı', (tester) async {
    await pumpScreen(tester, sending: true, orders: [
      _order(
        status: PendingOrderStatus.priceChanged,
        serverTotalKurus: 19800,
      ),
    ]);

    expect(
      tester.widget<FilledButton>(_filled('Yeni fiyatla gönder')).onPressed,
      isNull,
    );
  });

  testWidgets('320 px ve 2.0 yazı ölçeğinde (sipariş listesi) taşma yok',
      (tester) async {
    await pumpScreen(tester, size: _narrow, textScale: 2, orders: [
      _order(),
      _order(
        key: 'k2',
        status: PendingOrderStatus.priceChanged,
        serverTotalKurus: 19800,
      ),
      _order(
        key: 'k3',
        status: PendingOrderStatus.rejected,
        message: 'Ürün satışta değil.',
      ),
    ]);

    expect(find.text('Bekleyen siparişler'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320 px ve 2.0 yazı ölçeğinde (boş durum) taşma yok',
      (tester) async {
    await pumpScreen(tester, size: _narrow, textScale: 2);

    expect(find.text('Bekleyen sipariş yok'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('PendingOrdersTile', () {
    Future<void> pumpTile(
      WidgetTester tester,
      List<PendingOrder> orders,
    ) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          pendingOrdersProvider.overrideWith((ref) => Stream.value(orders)),
        ],
        child: const MaterialApp(
          home: Scaffold(body: PendingOrdersTile()),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('sipariş yoksa görünmez', (tester) async {
      await pumpTile(tester, const []);

      expect(find.byType(ListTile), findsNothing);
      expect(find.textContaining('gönderilmeyi bekliyor'), findsNothing);
    });

    testWidgets('bekleyen sipariş sayısını ve bağlantı metnini gösterir',
        (tester) async {
      await pumpTile(tester, [_order(), _order(key: 'k2')]);

      expect(find.text('2 sipariş gönderilmeyi bekliyor'), findsOneWidget);
      expect(find.text('Bağlantı gelince kendiliğinden gönderilir'),
          findsOneWidget);
    });

    testWidgets('karar gerekiyorsa uyarı metni ve ikon', (tester) async {
      await pumpTile(tester, [
        _order(),
        _order(
          key: 'k2',
          status: PendingOrderStatus.rejected,
          message: 'Ürün satışta değil.',
        ),
      ]);

      expect(find.text('2 sipariş gönderilmeyi bekliyor'), findsOneWidget);
      expect(
          find.text('1 sipariş için karar vermeniz gerekiyor'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    });
  });
}
