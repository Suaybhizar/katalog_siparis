import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/network/api_error.dart';
import 'package:katalog_siparis/features/catalog/data/admin_product_dto.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_data.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_store.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_admin_repository.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/domain/admin_product.dart';

ProductDraft _draft({
  String barcode = '12345678',
  String name = 'Yeni Krem',
  int priceKurus = 123456,
  bool isActive = true,
}) =>
    ProductDraft(
      barcode: barcode,
      name: name,
      brandId: 1,
      categoryId: 1,
      unit: 'Adet',
      packSize: 12,
      vatRate: 20,
      basePriceKurus: priceKurus,
      isActive: isActive,
    );

Matcher _fails(int status) => throwsA(
    isA<DioException>().having((e) => e.response?.statusCode, 'durum', status));

void main() {
  late FakeProductAdminRepository admin;
  late FakeProductRepository catalog;

  setUp(() {
    final store = FakeCatalogStore();
    admin = FakeProductAdminRepository(store);
    catalog = FakeProductRepository(store: store);
  });

  group('JSON', () {
    test('yanit cozulur, fiyat kurusa cevrilir', () {
      final p = adminProductFromJson({
        'id': 7,
        'barcode': '8690000000012',
        'name': 'Krem',
        'brand': {'id': 1, 'name': 'A'},
        'category': {'id': 2, 'name': 'B'},
        'unit': 'Adet',
        'packSize': 24,
        'vatRate': 20.00,
        'basePrice': '1234.56',
        'isActive': false,
        'imageUrl': null,
        'thumbnailUrl': null,
        'rowVersion': 'AAAB',
      });
      expect(p.basePriceKurus, 123456);
      expect(p.vatRate, 20);
      expect(p.isActive, isFalse);
      expect(p.rowVersion, 'AAAB');
    });

    test('eklemede barkod var, surum yok; fiyat metin gider', () {
      final json = productDraftToJson(_draft(barcode: ' 12345678 '));
      expect(json['barcode'], '12345678');
      expect(json['basePrice'], '1234.56');
      expect(json.containsKey('rowVersion'), isFalse);
    });

    test('guncellemede barkod gonderilmez, surum gonderilir', () {
      final json = productDraftToJson(_draft(), rowVersion: 'AAAB');
      expect(json.containsKey('barcode'), isFalse);
      expect(json['rowVersion'], 'AAAB');
    });
  });

  group('ProductRules', () {
    test('13 haneli barkodda kontrol hanesi aranir, digerlerinde aranmaz', () {
      expect(ProductRules.barcode('8690000000012'), isNull);
      expect(ProductRules.barcode('8690000000013'), contains('kontrol hanesi'));
      expect(ProductRules.barcode('12345678'), isNull);
      expect(ProductRules.barcode('12A'), contains('rakam'));
      expect(ProductRules.barcode(' '), 'Barkod zorunludur.');
    });

    test('KDV ve koli ici sinirlari', () {
      expect(ProductRules.vatRate('0'), isNull);
      expect(ProductRules.vatRate('101'), isNotNull);
      expect(ProductRules.vatRate('8,5'), isNotNull);
      expect(ProductRules.packSize('0'), isNotNull);
      expect(ProductRules.packSize('1'), isNull);
    });
  });

  test('eklenen urun katalogda da gorunur', () async {
    final saved = await admin.createProduct(_draft());
    expect(saved.id, 31);
    expect((await catalog.getByBarcode('12345678'))?.priceKurus, 123456);
  });

  test('pasif urun yonetimde gorunur, katalogda gorunmez', () async {
    await admin.createProduct(_draft(isActive: false));
    expect(await catalog.getByBarcode('12345678'), isNull);
    final passive =
        await admin.getProducts(const AdminProductQuery(isActive: false));
    expect(passive.items.single.barcode, '12345678');
  });

  test('kayitli barkod 409; silinmis urun ayni kimlikle geri gelir', () async {
    final barcode = FakeCatalogData.barcodeOf(1);
    await expectLater(
        admin.createProduct(_draft(barcode: barcode)), _fails(409));

    await admin.deleteProduct(1);
    expect(await catalog.getByBarcode(barcode), isNull);
    await expectLater(admin.getProduct(1), _fails(404));

    final restored = await admin.createProduct(_draft(barcode: barcode));
    expect(restored.id, 1);
    expect(restored.name, 'Yeni Krem');
  });

  test('eski surumle guncelleme 409, guncel surumle basarili', () async {
    final first = await admin.getProduct(1);
    final second = await admin.updateProduct(1, _draft(name: 'Bir'),
        rowVersion: first.rowVersion);
    expect(second.barcode, first.barcode, reason: 'barkod degismez');
    await expectLater(
      admin.updateProduct(1, _draft(name: 'Iki'), rowVersion: first.rowVersion),
      _fails(409),
    );
    expect((await admin.getProduct(1)).name, 'Bir');
  });

  test('gecersiz alan 400 ve alan adiyla doner', () async {
    try {
      await admin.createProduct(_draft(name: ''));
      fail('400 beklenirdi');
    } catch (e) {
      expect(apiFieldErrors(e), {'name': 'Ürün adı zorunludur.'});
    }
  });

  test('kategori filtresi alt kategorileri kapsar', () async {
    final result = await admin
        .getProducts(const AdminProductQuery(categoryId: 1, pageSize: 100));
    expect(result.items.map((p) => p.categoryId).toSet(), {1, 5});
  });
}
