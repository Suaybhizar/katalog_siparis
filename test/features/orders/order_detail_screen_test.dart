import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/domain/auth_session.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/orders/application/order_providers.dart';
import 'package:katalog_siparis/features/orders/data/fake_order_repository.dart';
import 'package:katalog_siparis/features/orders/domain/order.dart';
import 'package:katalog_siparis/features/orders/domain/order_line.dart';
import 'package:katalog_siparis/features/orders/domain/order_status.dart';
import 'package:katalog_siparis/features/orders/domain/order_status_change.dart';
import 'package:katalog_siparis/features/orders/presentation/order_detail_screen.dart';
import 'package:katalog_siparis/features/orders/presentation/widgets/order_status_chip.dart';

import '../../helpers/auth_overrides.dart';

FakeOrderRecord _record(OrderStatus status, {int? createdBy}) =>
    FakeOrderRecord(
      order: Order(
        id: 'S-00007',
        customerId: 'C001',
        customerName: 'Güzellik Dünyası Kozmetik',
        createdAt: DateTime.utc(2026, 12, 23, 7),
        status: status,
        lines: const [
          OrderLine(
            barcode: '8690000000011',
            productName: 'Nemlendirici Yüz Kremi 50 ml',
            unitsPerCase: 24,
            caseCount: 1,
            unitPriceKurus: 7500,
            vatRate: 20,
          ),
        ],
        history: [
          OrderStatusChange(
            from: null,
            to: status,
            changedByName: 'Örnek Satış Temsilcisi',
            changedAt: DateTime.utc(2026, 12, 23, 7),
          ),
        ],
      ),
      createdByUserId: createdBy,
    );

Future<void> _pump(WidgetTester tester,
    {required UserRole role,
    required FakeOrderRecord record,
    Size size = const Size(400, 860)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final AppUser user = demoUser(role);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      currentUserProvider.overrideWithValue(user),
      orderRepositoryProvider.overrideWithValue(FakeOrderRepository(
        currentUser: () => user,
        clock: () => DateTime.utc(2026, 12, 23, 9, 30),
        initialOrders: [record],
      )),
    ],
    child: const MaterialApp(home: OrderDetailScreen(orderId: 'S-00007')),
  ));
  await tester.pumpAndSettle();
}

Finder _chip(String label) => find.descendant(
    of: find.byType(OrderStatusChip), matching: find.text(label));

void main() {
  for (final (name, size) in const [
    ('telefon', Size(400, 860)),
    ('genis ekran', Size(1280, 900)),
  ]) {
    testWidgets('Personel siparisi onaylar, gecmiste gorunur ($name)',
        (tester) async {
      await _pump(tester,
          role: UserRole.staff,
          record: _record(OrderStatus.submitted, createdBy: 3),
          size: size);

      expect(_chip('Gönderildi'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Onayla'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'İptal et'), findsOneWidget);
      expect(find.text('Oluşturuldu · Gönderildi'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Onayla'));
      await tester.pumpAndSettle();

      expect(_chip('Onaylandı'), findsOneWidget);
      expect(find.text('Gönderildi → Onaylandı'), findsOneWidget);
      // 09:30 UTC = 12:30 Istanbul
      expect(find.text('Örnek Personel · 23.12.2026 12:30'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Hazırlamaya başla'),
          findsOneWidget);
    });
  }

  testWidgets('Iptal onay penceresi, not gecmise yazilir', (tester) async {
    await _pump(tester,
        role: UserRole.admin, record: _record(OrderStatus.shipped));

    await tester.tap(find.widgetWithText(OutlinedButton, 'İptal et'));
    await tester.pumpAndSettle();
    expect(find.text('S-00007 iptal edilsin mi?'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Müşteri vazgeçti');
    await tester.tap(find.text('Siparişi iptal et'));
    await tester.pumpAndSettle();

    expect(_chip('İptal'), findsOneWidget);
    expect(find.text('Not: Müşteri vazgeçti'), findsOneWidget);
    expect(find.text('Sipariş iptal edildi; başka adım yok.'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('Iptal penceresinde vazgecilirse durum degismez', (tester) async {
    await _pump(tester,
        role: UserRole.admin, record: _record(OrderStatus.approved));

    await tester.tap(find.widgetWithText(OutlinedButton, 'İptal et'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();

    expect(_chip('Onaylandı'), findsOneWidget);
  });

  testWidgets('Temsilci kendi taslagini gonderir', (tester) async {
    final rep = demoUser(UserRole.salesRep);
    await _pump(tester,
        role: UserRole.salesRep,
        record: _record(OrderStatus.draft, createdBy: rep.id));

    await tester.tap(find.widgetWithText(FilledButton, 'Gönder'));
    await tester.pumpAndSettle();

    expect(_chip('Gönderildi'), findsOneWidget);
    expect(find.text('Bu sipariş için yapabileceğiniz bir adım yok.'),
        findsOneWidget);
  });

  testWidgets('Bayi durumu ve gecmisi gorur, dugme yok', (tester) async {
    final dealer = demoUser(UserRole.dealer);
    await _pump(tester,
        role: UserRole.dealer,
        record: _record(OrderStatus.draft, createdBy: dealer.id));

    expect(_chip('Taslak'), findsOneWidget);
    expect(find.text('Durum geçmişi'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('Iskontolu siparis sunucu toplamlarini gosterir', (tester) async {
    final record = FakeOrderRecord(
      order: Order(
        id: 'S-00007',
        customerId: 'C001',
        customerName: 'Güzellik Dünyası Kozmetik',
        createdAt: DateTime.utc(2026, 12, 23, 7),
        status: OrderStatus.submitted,
        number: 'SP-2026-000007',
        lines: const [
          OrderLine(
            barcode: '8690000000011',
            productName: 'Nemlendirici Yüz Kremi 50 ml',
            unitsPerCase: 24,
            caseCount: 1,
            unitPriceKurus: 7500,
            vatRate: 20,
            discountRate: 10,
            lineDiscountKurus: 18000,
            lineTotalKurus: 162000,
            lineVatKurus: 32400,
          ),
        ],
        // Sunucu degerleri satirlardan farkli: yuvarlama sunucuda.
        subtotalKurus: 162000,
        vatKurus: 32400,
        discountKurus: 18000,
        grandTotalKurus: 194555,
      ),
    );
    await _pump(tester, role: UserRole.staff, record: record);

    expect(find.text('İskonto'), findsOneWidget);
    expect(find.text('-₺180,00'), findsOneWidget);
    expect(find.text('₺1.945,55'), findsOneWidget);
    expect(find.text('₺1.944,00'), findsNothing);
    expect(find.textContaining('%10 iskonto'), findsOneWidget);
  });
}
