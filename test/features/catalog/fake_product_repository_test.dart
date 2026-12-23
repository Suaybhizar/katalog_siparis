import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/barcode/ean13.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_data.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/domain/product_image_upload.dart';
import 'package:katalog_siparis/features/catalog/domain/price_source.dart';
import 'package:katalog_siparis/features/catalog/domain/product_query.dart';

/// Sahte repository sunucunun davranisini taklit etmeli (sayfalama, filtre,
/// Turkce arama, fiyat cozumu); boylece sahte modda gorulen ile API ayni olur.
void main() {
  final repo = FakeProductRepository();
  final b = FakeCatalogData.barcodeOf;

  Future<List<String>> barcodes(ProductQuery q) async =>
      (await repo.getProducts(q)).items.map((p) => p.barcode).toList();

  test('30 urun, hepsi gecerli EAN-13', () async {
    final page = await repo.getProducts(const ProductQuery(pageSize: 100));
    expect(page.totalCount, 30);
    expect(page.items.every((p) => isValidEan13(p.barcode)), isTrue);
  });

  test('sayfalama cakismasiz ve hasMore dogru', () async {
    final p1 = await repo.getProducts(const ProductQuery(page: 1));
    final p2 = await repo.getProducts(const ProductQuery(page: 2));
    expect(p1.items, hasLength(20));
    expect(p1.hasMore, isTrue);
    expect(p2.items, hasLength(10));
    expect(p2.hasMore, isFalse);
    expect(
        p1.items
            .map((p) => p.barcode)
            .toSet()
            .intersection(p2.items.map((p) => p.barcode).toSet()),
        isEmpty);
  });

  test('gecersiz sayfa boyutu reddedilir', () {
    expect(() => repo.getProducts(const ProductQuery(pageSize: 101)),
        throwsArgumentError);
    expect(() => repo.getProducts(const ProductQuery(page: 0)),
        throwsArgumentError);
  });

  test('varsayilan sira Turkce alfabe', () async {
    final names = (await repo.getProducts(const ProductQuery(pageSize: 100)))
        .items
        .map((p) => p.name)
        .toList();
    expect(names.first, 'Allık Pembe');
    expect(names.indexOf('Çocuk Güneş Kremi SPF 50+ 100 ml'),
        lessThan(names.indexOf('Deodorant Erkek 150 ml')));
    expect(names.indexOf('Şampuan Onarıcı 400 ml'),
        greaterThan(names.indexOf('Sıvı Sabun 1 L')));
  });

  test('kategori filtresi alt kategorileri kapsar', () async {
    final skin =
        await barcodes(const ProductQuery(categoryId: 1, pageSize: 100));
    expect(skin, contains(b(3))); // Gunes Bakimi, Cilt Bakimi'nin alti
    expect(skin, contains(b(1)));
    expect(skin, isNot(contains(b(4))));
  });

  test('marka filtresi', () async {
    final page =
        await repo.getProducts(const ProductQuery(brandId: 3, pageSize: 100));
    expect(page.items.every((p) => p.brandId == 3), isTrue);
    expect(page.items, isNotEmpty);
  });

  test('arama Turkce harf ve buyuk/kucuk harf duyarsiz, marka ve barkod basi',
      () async {
    for (final term in ['sampuan', 'ŞAMPUAN', '  Şampuan ']) {
      expect(await barcodes(ProductQuery(search: term)),
          containsAll([b(4), b(16)]),
          reason: term);
    }
    expect(await barcodes(const ProductQuery(search: 'ISLAK')), [b(19)]);
    expect(
        await barcodes(
            const ProductQuery(search: 'ornek marka c', pageSize: 100)),
        contains(b(4)));
    expect(
        await barcodes(
            const ProductQuery(search: '86900000001', pageSize: 100)),
        unorderedEquals([for (var i = 10; i < 20; i++) b(i)]));
  });

  test('fiyat onceligi: ozel → musteri listesi → genel', () async {
    Future<(int, PriceSource)> price(int no, String? customer) async {
      final p = (await repo.getByBarcode(b(no), customerId: customer))!;
      return (p.priceKurus, p.priceSource);
    }

    expect(await price(1, null), (8990, PriceSource.general));
    expect(await price(1, 'C001'), (7500, PriceSource.special));
    expect(
        await price(2, 'C001'), (5805, PriceSource.priceList)); // 64,50 x 0,90
    expect(await price(20, 'C001'), (7490, PriceSource.general)); // listede yok
    expect(await price(1, 'C002'),
        (8990, PriceSource.general)); // C001'in fiyati sizmaz
    expect(await price(7, 'C002'), (8900, PriceSource.special));
  });

  test('fiyata gore siralama cozulmus fiyati kullanir', () async {
    final items = (await repo.getProducts(const ProductQuery(
            sort: ProductSort.priceAsc, customerId: 'C001', pageSize: 100)))
        .items;
    final prices = items.map((p) => p.priceKurus).toList();
    expect(prices, [...prices]..sort());
  });

  test('getByBarcodes yalnizca istenenleri, musteri fiyatiyla dondurur',
      () async {
    final items = await repo
        .getByBarcodes([b(1), b(6), b(1), '0000000000000'], customerId: 'C001');
    expect(items.map((p) => p.barcode), unorderedEquals([b(1), b(6)]));
    expect(items.firstWhere((p) => p.barcode == b(1)).priceKurus, 7500);
  });

  test('marka ve kategoriler', () async {
    expect((await repo.getBrands()).map((x) => x.name),
        ['Örnek Marka A', 'Örnek Marka B', 'Örnek Marka C']);
    final categories = await repo.getCategories();
    expect(categories.firstWhere((c) => c.name == 'Güneş Bakımı').parentId, 1);
  });

  group('gorsel yukleme', () {
    final barcode = FakeCatalogData.barcodeOf(1);
    final png =
        Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1]);
    final webp = Uint8List.fromList('RIFF0000WEBP'.codeUnits);

    Matcher problem(int status, [String? message]) => throwsA(
          isA<DioException>()
              .having((e) => e.response?.statusCode, 'status', status)
              .having(
                (e) => (e.response?.data as Map)['errors']?['file']?.single,
                'errors.file',
                message,
              ),
        );

    test('liste, detay ve barkod sorgusunda musteriyle de gelir', () async {
      final url = await repo.uploadImage(barcode, png);
      expect(url, startsWith('data:image/png;base64,'));

      for (final customerId in [null, 'C001']) {
        final page = await repo
            .getProducts(ProductQuery(pageSize: 100, customerId: customerId));
        final listed = page.items.singleWhere((p) => p.barcode == barcode);
        final detail = await repo.getByBarcode(barcode, customerId: customerId);
        final many =
            await repo.getByBarcodes([barcode], customerId: customerId);
        expect([listed.imageUrl, detail?.imageUrl, many.single.imageUrl],
            [url, url, url]);
      }
      expect((await repo.getByBarcode(barcode, customerId: 'C001'))?.priceKurus,
          7500);
      expect((await FakeProductRepository().getByBarcode(barcode))?.imageUrl,
          isNull);
    });

    test('yeniden yukleme eskisini degistirir', () async {
      await repo.uploadImage(barcode, png);
      final url = await repo.uploadImage(barcode, webp);

      expect(url, startsWith('data:image/webp;base64,'));
      expect((await repo.getByBarcode(barcode))?.imageUrl, url);
    });

    test('2 MB sinirdir', () async {
      Uint8List jpeg(int length) =>
          Uint8List(length)..setAll(0, const [0xFF, 0xD8, 0xFF]);

      await repo.uploadImage(barcode, jpeg(ProductImageUpload.maxBytes));
      await expectLater(
        repo.uploadImage(barcode, jpeg(ProductImageUpload.maxBytes + 1)),
        problem(400, 'Görsel en fazla 2 MB olabilir.'),
      );
    });

    test('bos ve desteklenmeyen icerik 400', () async {
      await expectLater(repo.uploadImage(barcode, Uint8List(0)),
          problem(400, 'Görsel seçilmelidir.'));
      await expectLater(
        repo.uploadImage(barcode, Uint8List.fromList('GIF89a'.codeUnits)),
        problem(400, 'Yalnızca JPG, PNG veya WebP görsel yüklenebilir.'),
      );
    });

    test('olmayan barkod 404', () async {
      await expectLater(repo.uploadImage('0000000000000', png), problem(404));
    });
  });
}
