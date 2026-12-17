import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/network/api_error.dart';
import 'package:katalog_siparis/features/customers/application/customer_admin_providers.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/customer_dto.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/customers/domain/customer_detail.dart';

void main() {
  late FakeCustomerRepository repo;
  late ProviderContainer container;

  setUp(() {
    repo = FakeCustomerRepository();
    container = ProviderContainer(overrides: [
      customerRepositoryProvider.overrideWithValue(repo),
    ]);
  });
  tearDown(() => container.dispose());

  CustomerAdminActions actions() =>
      container.read(customerAdminActionsProvider);

  Future<List<String>> listedCodes(CustomerListScope scope) async =>
      (await container.read(customerListProvider(scope).future))
          .items
          .map((c) => c.code)
          .toList();

  group('CustomerAdminActions', () {
    test('ekleme sonrasi iki liste de yenilenir', () async {
      expect(await listedCodes(CustomerListScope.management),
          isNot(contains('Y001')));
      expect(await listedCodes(CustomerListScope.selection),
          isNot(contains('Y001')));

      await actions()
          .save(const CustomerDraft(code: 'Y001', name: 'Yeni Bayi'));

      expect(await listedCodes(CustomerListScope.management), contains('Y001'));
      expect(await listedCodes(CustomerListScope.selection), contains('Y001'));
    });

    test('secili musteri guncellenince secim de guncellenir; pasifse kalkar',
        () async {
      final detail = await repo.getCustomer('C002');
      container.read(selectedCustomerProvider.notifier).state =
          detail.toSummary();

      final renamed = await actions().save(
        const CustomerDraft(
            code: 'C002', name: 'Işıl Parfümeri A.Ş.', city: 'İzmir'),
        existing: detail,
      );
      expect(container.read(selectedCustomerProvider)?.name,
          'Işıl Parfümeri A.Ş.');

      await actions().save(
        const CustomerDraft(code: 'C002', name: 'Işıl', isActive: false),
        existing: renamed,
      );
      expect(container.read(selectedCustomerProvider), isNull);
      expect(await listedCodes(CustomerListScope.selection),
          isNot(contains('C002')));
      expect(await listedCodes(CustomerListScope.management), contains('C002'));
    });

    test('eski surumle guncelleme 409 olur ve kayit degismez', () async {
      final stale = await repo.getCustomer('C004');
      await actions().save(const CustomerDraft(code: 'C004', name: 'Önce'),
          existing: stale);

      final call = actions().save(
          const CustomerDraft(code: 'C004', name: 'Sonra'),
          existing: stale);

      await expectLater(call, throwsA(predicate(isConflict)));
      expect((await repo.getCustomer('C004')).name, 'Önce');
    });

    test('bagli aktif bayi kullanicisi varken silme 409; secim korunur',
        () async {
      final c001 = (await repo.getCustomer('C001')).toSummary();
      container.read(selectedCustomerProvider.notifier).state = c001;

      await expectLater(
          actions().delete('C001'), throwsA(predicate(isConflict)));
      expect(container.read(selectedCustomerProvider), c001);
    });

    test('silinen musteri listelerden ve secimden kalkar', () async {
      container.read(selectedCustomerProvider.notifier).state =
          (await repo.getCustomer('C004')).toSummary();

      await actions().delete('C004');

      expect(container.read(selectedCustomerProvider), isNull);
      expect(await listedCodes(CustomerListScope.management),
          isNot(contains('C004')));
    });

    test('gecersiz girdi alan bazli 400 doner', () async {
      final error = await actions()
          .save(const CustomerDraft(code: '', name: '', taxNumber: '12'))
          .then<Object?>((_) => null, onError: (Object e) => e);

      expect(apiFieldErrors(error!), {
        'code': 'Müşteri kodu zorunludur.',
        'title': 'Unvan zorunludur.',
        'taxNumber': 'Vergi numarası 10 (VKN) veya 11 (TCKN) haneli olmalıdır.',
      });
    });
  });

  group('CustomerRules', () {
    test('sunucudaki kurallarla ayni', () {
      expect(CustomerRules.code('  '), isNotNull);
      expect(CustomerRules.code('A' * 21), isNotNull);
      expect(CustomerRules.code('C001'), isNull);
      expect(CustomerRules.taxNumber(''), isNull);
      expect(CustomerRules.taxNumber('1234567890'), isNull);
      expect(CustomerRules.taxNumber('12345678901'), isNull);
      expect(CustomerRules.taxNumber('123456789'), isNotNull);
      expect(CustomerRules.taxNumber('12345A7890'), isNotNull);
      expect(CustomerRules.email('a@b.com'), isNull);
      expect(CustomerRules.email('ab.com'), isNotNull);
      expect(CustomerRules.maxLength(20, 'Telefon')('1' * 21),
          'Telefon en fazla 20 karakter olabilir.');
    });
  });

  group('JSON', () {
    test('guncelleme govdesi kodu icermez, bos alan null gider', () {
      final json = updateCustomerJson(
        const CustomerDraft(code: 'C001', name: ' Unvan ', phone: '  '),
        'AAAAAAAAB9E=',
      );
      expect(json.containsKey('code'), isFalse);
      expect(json['title'], 'Unvan');
      expect(json['phone'], isNull);
      expect(json['rowVersion'], 'AAAAAAAAB9E=');
    });

    test('ayrinti JSON\'u domain modeline cevrilir', () {
      final detail = customerDetailFromJson({
        'id': 5,
        'code': 'C005',
        'title': 'Test',
        'taxNumber': '1234567890',
        'salesRepUserId': 7,
        'salesRepName': 'Selin',
        'isActive': true,
        'rowVersion': 'AAAAAAAAB9E=',
      });
      expect(detail.id, '5');
      expect(detail.salesRepName, 'Selin');
      expect(detail.rowVersion, 'AAAAAAAAB9E=');
    });
  });

  group('apiFieldErrors', () {
    test('400 disinda bos, anahtarlar camelCase', () {
      DioException withStatus(int status, Object data) {
        final r = RequestOptions(path: '/');
        return DioException(
          requestOptions: r,
          response: Response(requestOptions: r, statusCode: status, data: data),
        );
      }

      expect(
        apiFieldErrors(withStatus(400, {
          'errors': {
            'SalesRepUserId': ['Seçilen satış temsilcisi bulunamadı.'],
          },
        })),
        {'salesRepUserId': 'Seçilen satış temsilcisi bulunamadı.'},
      );
      expect(apiFieldErrors(withStatus(409, {'title': 'x'})), isEmpty);
      expect(apiFieldErrors(Exception('x')), isEmpty);
    });
  });
}
