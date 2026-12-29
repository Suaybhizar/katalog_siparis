import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/paging/paged_result.dart';
import 'package:katalog_siparis/features/customers/application/deleted_customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/customers/domain/deleted_customer.dart';
import 'package:katalog_siparis/features/customers/presentation/admin/deleted_customers_screen.dart';
import 'package:material_ui/material_ui.dart';

final _deleted = DeletedCustomer(
  id: '7',
  code: 'C007',
  name: 'Silinmiş Uzun Unvanlı Kozmetik ve Itriyat Ticaret Limited Şirketi',
  city: 'İzmir',
  deletedAt: DateTime.utc(2026, 12, 22, 21, 30),
  rowVersion: '3',
);

Future<void> _pump(
  WidgetTester tester,
  DeletedCustomerRepository repository, {
  Size size = const Size(400, 800),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      deletedCustomerRepositoryProvider.overrideWithValue(repository),
    ],
    child: MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const DeletedCustomersScreen(),
    ),
  ));
  await tester.pumpAndSettle();
}

/// Ilk istekte hata, sonra bos liste.
class _FailingOnce implements DeletedCustomerRepository {
  bool failed = false;

  @override
  Future<PagedResult<DeletedCustomer>> getDeletedCustomers(
      {String search = '', int page = 1}) async {
    if (!failed) {
      failed = true;
      throw Exception('ag');
    }
    return const PagedResult(items: [], page: 1, pageSize: 30, totalCount: 0);
  }

  @override
  Future<void> anonymizeCustomer(String id, {required String rowVersion}) =>
      throw UnimplementedError();
}

void main() {
  testWidgets('uyari okunup onaylaninca musteri anonim olur', (tester) async {
    final repo = FakeCustomerRepository(deleted: [_deleted]);
    await _pump(tester, repo);
    expect(find.textContaining('Silindi: 23.12.2026'), findsOneWidget);

    await tester.tap(find.text('Anonimleştir'));
    await tester.pumpAndSettle();
    expect(find.textContaining('geri alınamaz'), findsOneWidget);
    expect(find.textContaining('eski yedekler silinmez'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Anonimleştir'));
    await tester.pumpAndSettle();

    expect(find.text('Anonim müşteri #7'), findsOneWidget);
    expect(find.text('Anonim'), findsOneWidget);
    expect(find.textContaining('Silinmiş Uzun'), findsNothing);
    expect(find.text('Anonimleştir'), findsNothing);
  });

  testWidgets('vazgecilirse bir sey degismez', (tester) async {
    final repo = FakeCustomerRepository(deleted: [_deleted]);
    await _pump(tester, repo);
    await tester.tap(find.text('Anonimleştir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect((await repo.getDeletedCustomers()).items.single.isAnonymized, false);
  });

  testWidgets('kayit arada degistiyse mesaj gosterilir, liste tazelenir',
      (tester) async {
    final repo = FakeCustomerRepository(deleted: [_deleted]);
    await _pump(tester, repo);
    await repo.anonymizeCustomer('7', rowVersion: '3');
    await tester.tap(find.text('Anonimleştir'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Anonimleştir'));
    await tester.pumpAndSettle();
    expect(find.text('Müşteri zaten anonimleştirilmiş.'), findsOneWidget);
    expect(find.text('Anonim'), findsOneWidget);
  });

  testWidgets('hata ekraninda Tekrar dene; bos listede mesaj', (tester) async {
    await _pump(tester, _FailingOnce());
    expect(find.text('Silinen müşteriler yüklenemedi'), findsOneWidget);
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.text('Silinen müşteri yok'), findsOneWidget);
  });

  for (final width in const [400.0, 1280.0]) {
    testWidgets('${width.toInt()} px, yazi 2 kat: tasma yok', (tester) async {
      await _pump(tester, FakeCustomerRepository(deleted: [_deleted]),
          size: Size(width, 800), textScale: 2);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Anonimleştir'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  test('silinen musteri sahte depoda Silinenler listesine gecer', () async {
    final repo = FakeCustomerRepository();
    await repo.deleteCustomer('C002');
    expect((await repo.getDeletedCustomers(search: 'isil')).items.single.code,
        'C002');
  });
}
