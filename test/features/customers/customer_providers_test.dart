import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/customer_dto.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/customers/domain/customer.dart';
import 'package:katalog_siparis/features/customers/domain/customer_query.dart';

List<FakeCustomer> _many(int count, {bool Function(int i)? inactive}) => [
      for (var i = 1; i <= count; i++)
        FakeCustomer(Customer(
          id: '$i',
          code: 'K${i.toString().padLeft(3, '0')}',
          name: 'Müşteri ${i.toString().padLeft(3, '0')}',
          isActive: !(inactive?.call(i) ?? false),
        )),
    ];

void main() {
  group('customerPageFromJson', () {
    test('sunucu alanlarini domain modeline cevirir', () {
      final page = customerPageFromJson({
        'items': [
          {
            'id': 12,
            'code': 'C001',
            'title': 'Güzellik Dünyası',
            'city': 'İstanbul',
            'priceListId': 2,
            'priceListName': 'Bayi',
            'isActive': true,
          },
          {'id': 13, 'code': 'C002', 'title': 'Işıl', 'isActive': false},
        ],
        'page': 2,
        'pageSize': 30,
        'totalCount': 62,
      });

      expect(page.items.first.id, '12');
      expect(page.items.first.name, 'Güzellik Dünyası');
      expect(page.items.first.priceListId, 2);
      expect(page.items.last.city, isNull);
      expect(page.items.last.isActive, isFalse);
      expect(page.hasMore, isTrue); // 2 * 30 < 62
    });
  });

  group('FakeCustomerRepository', () {
    final repo = FakeCustomerRepository();

    Future<List<String>> codes(String search) async =>
        (await repo.getCustomers(CustomerQuery(search: search)))
            .items
            .map((c) => c.code)
            .toList();

    test('Turkce harf ve buyuk/kucuk harf duyarsiz arar', () async {
      expect(await codes('izmir'), ['C002']);
      expect(await codes('ISIL'), ['C002']);
      expect(await codes('cicek'), ['C004']);
    });

    test('vergi numarasinda yalnizca baslangic eslesir', () async {
      expect(await codes('12345'), ['C001']);
      expect(await codes('67890'), isEmpty);
    });
  });

  group('customerListProvider', () {
    ProviderContainer containerWith(List<FakeCustomer> customers) {
      final container = ProviderContainer(overrides: [
        customerRepositoryProvider
            .overrideWithValue(FakeCustomerRepository(customers: customers)),
      ]);
      addTearDown(container.dispose);
      return container;
    }

    test('ilk sayfayi yukler, loadMore sonrakini ekler', () async {
      final container = containerWith(_many(45));
      const scope = CustomerListScope.management;

      final first = await container.read(customerListProvider(scope).future);
      expect(first.items, hasLength(CustomerQuery.defaultPageSize));
      expect(first.hasMore, isTrue);

      await container.read(customerListProvider(scope).notifier).loadMore();
      final all = container.read(customerListProvider(scope)).requireValue;
      expect(all.items, hasLength(45));
      expect(all.hasMore, isFalse);
      expect(all.items.map((c) => c.id).toSet(), hasLength(45));
    });

    test('secim ekrani pasif musterileri gostermez, yonetim gosterir',
        () async {
      final container = containerWith(_many(6, inactive: (i) => i.isEven));

      final selection = await container
          .read(customerListProvider(CustomerListScope.selection).future);
      final management = await container
          .read(customerListProvider(CustomerListScope.management).future);

      expect(selection.items.every((c) => c.isActive), isTrue);
      expect(selection.totalCount, 3);
      expect(management.totalCount, 6);
    });

    test('arama degisince liste bastan yuklenir; aramalar birbirinden bagimsiz',
        () async {
      final container = containerWith(_many(45));
      const scope = CustomerListScope.management;
      await container.read(customerListProvider(scope).future);

      container.read(customerSearchQueryProvider(scope).notifier).state =
          'müşteri 044';
      final filtered = await container.read(customerListProvider(scope).future);

      expect(filtered.items.map((c) => c.code), ['K044']);
      expect(
          container
              .read(customerSearchQueryProvider(CustomerListScope.selection)),
          isEmpty);
    });
  });

  group('findOwnCustomer', () {
    test('bayinin kaydini kimlikle bulur, yoksa null', () async {
      final repo = FakeCustomerRepository();

      expect(
          (await findOwnCustomer(repo, 'C003'))?.name, 'Anadolu Ecza Deposu');
      expect(await findOwnCustomer(repo, 'YOK'), isNull);
    });
  });
}
