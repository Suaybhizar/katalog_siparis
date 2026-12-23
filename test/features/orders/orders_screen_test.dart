import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/orders/application/order_providers.dart';
import 'package:katalog_siparis/features/orders/domain/order.dart';
import 'package:katalog_siparis/features/orders/domain/order_line.dart';
import 'package:katalog_siparis/features/orders/domain/order_repository.dart';
import 'package:katalog_siparis/features/orders/domain/order_status.dart';
import 'package:katalog_siparis/features/orders/domain/order_summary.dart';
import 'package:katalog_siparis/features/orders/presentation/orders_screen.dart';
import 'package:material_ui/material_ui.dart';

const _total = 25;

class _PagedRepository implements OrderRepository {
  _PagedRepository({this.total = _total, this.failFirst = false});
  final int total;
  final bool failFirst;
  final pages = <int>[];

  @override
  Future<OrderPage> getOrders({int page = 1, int pageSize = 20}) async {
    pages.add(page);
    if (failFirst) {
      final req = RequestOptions(path: '/orders');
      throw DioException(
          requestOptions: req, type: DioExceptionType.connectionError);
    }
    final start = (page - 1) * pageSize;
    final end = (start + pageSize).clamp(0, total);
    return OrderPage(
      items: [
        for (var i = start; i < end; i++)
          OrderSummary(
            id: 'id$i',
            number: 'SP-2026-${(total - i).toString().padLeft(6, '0')}',
            customerId: 'C1',
            customerName: 'Güzellik Dünyası Kozmetik',
            status: OrderStatus.submitted,
            createdAt: DateTime.utc(2026, 12, 23, 7),
            lineCount: 1,
            totalQuantity: 24,
            grandTotalKurus: 216000,
          ),
      ],
      page: page,
      pageSize: pageSize,
      totalCount: total,
    );
  }

  @override
  Future<Order?> getOrder(String id) async => null;
  @override
  Future<Order> changeStatus(String id, OrderStatus to, {String? note}) =>
      throw UnimplementedError();
  @override
  Future<Order> submitOrder({
    required String customerId,
    required String customerName,
    required List<OrderLine> lines,
    required String idempotencyKey,
    String? note,
  }) =>
      throw UnimplementedError();
}

Future<_PagedRepository> _pump(WidgetTester tester, Size size,
    {int total = _total, bool failFirst = false}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = _PagedRepository(total: total, failFirst: failFirst);
  await tester.pumpWidget(ProviderScope(
    overrides: [orderRepositoryProvider.overrideWithValue(repo)],
    child: const MaterialApp(home: OrdersScreen()),
  ));
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  testWidgets('Ilk sayfa gorunur, sona kaydirinca ikinci sayfa yuklenir',
      (tester) async {
    final repo = await _pump(tester, const Size(360, 700));
    expect(repo.pages, [1]);
    expect(find.textContaining('SP-2026-000025'), findsOneWidget);
    expect(find.text('₺2.160,00'), findsWidgets);

    await tester.drag(find.byType(ListView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    expect(repo.pages, [1, 2]);
    await tester.drag(find.byType(ListView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    expect(find.textContaining('SP-2026-000001'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bos liste mesaji gorunur', (tester) async {
    await _pump(tester, const Size(360, 700), total: 0);
    expect(find.text('Henüz sipariş yok'), findsOneWidget);
  });

  testWidgets('Hata gorunumu ham exception yazmaz', (tester) async {
    await _pump(tester, const Size(360, 700), failFirst: true);
    expect(find.text('Siparişler yüklenemedi'), findsOneWidget);
    expect(find.textContaining('Sunucuya bağlanılamadı'), findsOneWidget);
    expect(find.textContaining('DioException'), findsNothing);
    expect(find.text('Tekrar dene'), findsOneWidget);
  });

  testWidgets('Genis ekranda tasma yok', (tester) async {
    await _pump(tester, const Size(1200, 800));
    expect(find.textContaining('SP-2026-000025'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
