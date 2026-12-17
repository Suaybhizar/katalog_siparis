import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/formatting/istanbul_time.dart';
import 'package:katalog_siparis/core/network/api_error.dart';
import 'package:katalog_siparis/features/pricing/data/fake_pricing_repository.dart';
import 'package:katalog_siparis/features/pricing/data/price_list_dto.dart';
import 'package:katalog_siparis/features/pricing/domain/customer_price.dart';
import 'package:katalog_siparis/features/pricing/domain/price_list.dart';

Matcher _problem(int status, [String? message]) => isA<DioException>()
    .having((e) => e.response?.statusCode, 'status', status)
    .having((e) => apiErrorMessage(e), 'message', message ?? anything);

void main() {
  group('DTO', () {
    test('fiyat listesi JSON okunur; tarih UTC', () {
      final list = priceListFromJson({
        'id': 3,
        'name': 'Kampanya',
        'isDefault': false,
        'validFrom': '2026-12-31T21:00:00+00:00',
        'validTo': null,
        'isCurrentlyValid': false,
        'itemCount': 4,
        'customerCount': 1,
        'rowVersion': 'AAAAAAAAB9E=',
      });
      expect(list.validFrom, DateTime.utc(2026, 12, 31, 21));
      expect(list.validFrom!.isUtc, isTrue);
      expect(list.validTo, isNull);
      expect(ValidityRange.firstDay(list.validFrom), DateTime.utc(2027));
      expect(list.isCurrentlyValid, isFalse);
      expect(list.itemCount, 4);
    });

    test('taslak JSON: ad kirpilir, tarih UTC ISO, rowVersion yalnizca PUT',
        () {
      final draft = PriceListDraft(
        name: '  Bayi  ',
        validFrom: ValidityRange.fromUtc(DateTime.utc(2027)),
        validTo: ValidityRange.toUtc(DateTime.utc(2027, 1, 31)),
      );
      final created = priceListJson(draft);
      expect(created['name'], 'Bayi');
      expect(created['validFrom'], '2026-12-31T21:00:00.000Z');
      expect(created['validTo'], '2027-01-31T21:00:00.000Z');
      expect(created.containsKey('rowVersion'), isFalse);
      expect(priceListJson(draft, rowVersion: 'x')['rowVersion'], 'x');
    });

    test('kalem tutarlari metinden kurusa; fiyat metin olarak gider', () {
      final item = priceListItemFromJson({
        'productId': 5,
        'barcode': '8690000000050',
        'productName': 'Saç Kremi',
        'brandName': 'Marka',
        'basePrice': '49.90',
        'price': '0.29',
      });
      expect(item.basePriceKurus, 4990);
      expect(item.priceKurus, 29);
      expect(priceInputJson(123456), {'price': '1234.56'});
    });

    test('urun secenegi marka nesnesinden ve basePrice alanindan', () {
      final p = productOptionFromJson({
        'id': 7,
        'barcode': '8690000000074',
        'name': 'Ruj',
        'brand': {'id': 2, 'name': 'Örnek Marka B'},
        'basePrice': '99.00',
        'price': '89.10',
      });
      expect((p.id, p.brandName, p.basePriceKurus), (7, 'Örnek Marka B', 9900));
    });
  });

  group('FakePricingRepository', () {
    late FakePricingRepository repo;
    setUp(() => repo = FakePricingRepository());

    test('varsayilan liste once gelir', () async {
      final lists = await repo.getPriceLists();
      expect(lists.map((l) => l.name), ['Genel Liste', 'Bayi']);
      expect(lists.first.isDefault, isTrue);
      expect(lists.last.itemCount, 15);
      expect(lists.last.customerCount, 2);
    });

    test('yeni liste varsayilan olunca eskisi birakilir (tek varsayilan)',
        () async {
      await repo
          .createPriceList(const PriceListDraft(name: 'Yeni', isDefault: true));
      final defaults =
          (await repo.getPriceLists()).where((l) => l.isDefault).toList();
      expect(defaults.map((l) => l.name), ['Yeni']);
    });

    test('varsayilan isareti dogrudan kaldirilamaz (400 isDefault)', () async {
      final general = await repo.getPriceList(1);
      final call = repo.updatePriceList(
        1,
        const PriceListDraft(name: 'Genel Liste'),
        rowVersion: general.rowVersion,
      );
      await expectLater(
        call,
        throwsA(isA<DioException>().having(
            (e) => apiFieldErrors(e).keys, 'fields', contains('isDefault'))),
      );
    });

    test('eski rowVersion 409', () async {
      final bayi = await repo.getPriceList(2);
      await repo.updatePriceList(2, const PriceListDraft(name: 'Bayi 2'),
          rowVersion: bayi.rowVersion);
      await expectLater(
        repo.updatePriceList(2, const PriceListDraft(name: 'Bayi 3'),
            rowVersion: bayi.rowVersion),
        throwsA(_problem(409)),
      );
    });

    test('ayni ad (Turkce harf duyarsiz) 409', () async {
      await expectLater(
        repo.createPriceList(const PriceListDraft(name: 'GENEL LİSTE')),
        throwsA(_problem(409, PricingRules.duplicateNameMessage)),
      );
    });

    test('baslangic bitisten once olmali (400 validTo)', () async {
      final day = DateTime.utc(2027, 3, 1);
      await expectLater(
        repo.createPriceList(
            PriceListDraft(name: 'Ters', validFrom: day, validTo: day)),
        throwsA(isA<DioException>().having(
            (e) => apiFieldErrors(e).keys, 'fields', contains('validTo'))),
      );
    });

    test('varsayilan veya atanmis liste silinemez; digeri silinir', () async {
      await expectLater(repo.deletePriceList(1), throwsA(_problem(409)));
      await expectLater(
        repo.deletePriceList(2),
        throwsA(_problem(
            409,
            'Bu fiyat listesi 2 müşteriye atanmış; önce müşterilerin '
            'listesini değiştirin.')),
      );
      final extra =
          await repo.createPriceList(const PriceListDraft(name: 'Gecici'));
      await repo.deletePriceList(extra.id);
      await expectLater(repo.getPriceList(extra.id), throwsA(_problem(404)));
    });

    test('gecerlilik su ana gore hesaplanir (bitis haric)', () async {
      final now = DateTime.utc(2027, 2, 1, 12);
      final repo = FakePricingRepository(now: () => now);
      final ended = await repo
          .createPriceList(PriceListDraft(name: 'Bitti', validTo: now));
      final running = await repo.createPriceList(PriceListDraft(
          name: 'Sürüyor',
          validFrom: now,
          validTo: now.add(const Duration(seconds: 1))));
      expect(ended.isCurrentlyValid, isFalse);
      expect(running.isCurrentlyValid, isTrue);
    });

    test('kalemler: Turkce arama, sayfalama, ekle/guncelle/sil', () async {
      final search = await repo.getItems(2, search: 'SAÇ');
      expect(search.items.map((i) => i.productName),
          everyElement(contains('Saç')));

      final page = await repo.getItems(1, pageSize: 10, page: 3);
      expect(
          (page.items.length, page.totalCount, page.hasMore), (10, 30, false));

      final added = await repo.upsertItem(2, 30, 3999);
      expect(added.priceKurus, 3999);
      await repo.upsertItem(2, 30, 4100);
      expect((await repo.getPriceList(2)).itemCount, 16);

      await repo.deleteItem(2, 30);
      await expectLater(repo.deleteItem(2, 30), throwsA(_problem(404)));
    });

    test('gecersiz fiyat 400, olmayan urun 404', () async {
      await expectLater(repo.upsertItem(2, 1, 0), throwsA(_problem(400)));
      await expectLater(repo.upsertItem(2, 999, 100), throwsA(_problem(404)));
    });

    test('urun aramasi bos metinde bos; barkodla bulur', () async {
      expect(await repo.searchProducts('  '), isEmpty);
      final byBarcode =
          await repo.searchProducts(FakePricingRepository.products[4].barcode);
      expect(byBarcode.single.id, 5);
    });
  });

  group('Musteriye ozel fiyat', () {
    test('DTO: tutarlar kurusa, kaynak enum', () {
      final price = customerPriceFromJson({
        'productId': 1,
        'barcode': '8690000000012',
        'productName': 'Krem',
        'brandName': 'Marka',
        'price': '75.00',
        'fallbackPrice': '80.91',
        'fallbackSource': 'CustomerList',
      });
      expect((price.priceKurus, price.fallbackKurus), (7500, 8091));
      expect(price.fallbackSource, FallbackSource.customerList);
      expect(
        customerPriceFromJson({
          ...{
            'productId': 1,
            'barcode': 'x',
            'productName': 'y',
            'price': '1',
            'fallbackPrice': '2',
          },
          'fallbackSource': 'DefaultList',
        }).fallbackSource,
        FallbackSource.defaultList,
      );
    });

    late FakePricingRepository repo;
    setUp(() => repo = FakePricingRepository());

    test('yedek fiyat: bayi musterisinde Bayi listesi, digerinde varsayilan',
        () async {
      final dealer = (await repo.getCustomerPrices('C001')).items;
      expect(dealer.map((p) => p.productId), containsAll([1, 4]));
      final krem = dealer.firstWhere((p) => p.productId == 1);
      expect(krem.priceKurus, 7500);
      expect(krem.fallbackSource, FallbackSource.customerList);
      expect(krem.fallbackKurus, 8091); // 89,90 * %90, yarim yukari

      final other = (await repo.getCustomerPrices('C002')).items;
      expect(other.map((p) => p.fallbackSource),
          everyElement(FallbackSource.defaultList));
    });

    test('Bayi listesinde olmayan urun varsayilan listeye duser', () async {
      final price = await repo.upsertCustomerPrice('C001', 20, 7000);
      expect(price.fallbackSource, FallbackSource.defaultList);
      expect(price.fallbackKurus, 7490);
    });

    test('varsayilan listede de yoksa temel fiyat', () async {
      await repo.deleteItem(1, 20);
      final price = await repo.upsertCustomerPrice('C002', 20, 7000);
      expect(price.fallbackSource, FallbackSource.base);
      expect(price.fallbackKurus, 7490);
    });

    test('ekle, guncelle, sil; olmayan fiyat 404, gecersiz fiyat 400',
        () async {
      await repo.upsertCustomerPrice('C004', 3, 10000);
      await repo.upsertCustomerPrice('C004', 3, 12000);
      final page = await repo.getCustomerPrices('C004', search: 'güneş');
      expect(page.items.single.priceKurus, 12000);

      await repo.deleteCustomerPrice('C004', 3);
      expect((await repo.getCustomerPrices('C004')).totalCount, 0);
      await expectLater(
        repo.deleteCustomerPrice('C004', 3),
        throwsA(_problem(404, 'Bu ürün için müşteriye özel fiyat yok.')),
      );
      await expectLater(
          repo.upsertCustomerPrice('C004', 3, 0), throwsA(_problem(400)));
    });
  });
}
