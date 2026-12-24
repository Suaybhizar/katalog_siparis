import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/network/api_error.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_admin_providers.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/data/api_catalog_admin_repository.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_admin_repository.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_store.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/domain/catalog_filters.dart';

import '../../helpers/auth_overrides.dart';

class _Server implements HttpClientAdapter {
  late RequestOptions request;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    request = options;
    return ResponseBody.fromString(
      jsonEncode({
        'id': 9,
        'name': 'X',
        'parentId': 1,
        'sortOrder': 3,
        'rowVersion': 'AAAB',
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType]
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Matcher _conflict(String message) => throwsA(predicate(
    (e) => isConflict(e!) && apiErrorMessage(e).contains(message), message));

void main() {
  late FakeCatalogStore store;
  late FakeCatalogAdminRepository repo;

  setUp(() {
    store = FakeCatalogStore();
    repo = FakeCatalogAdminRepository(store);
  });

  test('API: kategori guncelleme govdesi surumu ve ust kategoriyi tasir',
      () async {
    final server = _Server();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = server;
    final saved = await ApiCatalogAdminRepository(dio).updateCategory(
      9,
      const CategoryDraft(name: ' X ', parentId: 1, sortOrder: 3),
      rowVersion: 'AAAA',
    );
    expect(server.request.method, 'PUT');
    expect(server.request.path, '/categories/9');
    expect(server.request.data,
        {'name': 'X', 'parentId': 1, 'sortOrder': 3, 'rowVersion': 'AAAA'});
    expect(saved.rowVersion, 'AAAB');
  });

  test('ayni ad buyuk/kucuk harf ve I/İ farkiyla da 409', () async {
    await expectLater(repo.createBrand('ÖRNEK  MARKA a'),
        _conflict(CatalogNameRules.duplicateBrandMessage));
    await repo.createBrand('Işık');
    await expectLater(repo.createBrand('IŞIK'),
        _conflict(CatalogNameRules.duplicateBrandMessage));
  });

  test('ayni kategori adi baska ust kategoride serbest', () async {
    await expectLater(repo.createCategory(const CategoryDraft(name: 'makyaj')),
        _conflict(CatalogNameRules.duplicateCategoryMessage));
    final sub = await repo
        .createCategory(const CategoryDraft(name: 'Makyaj', parentId: 1));
    expect(sub.parentId, 1);
  });

  test('kullanilan marka silinemez; silinmis urun de sayilir', () async {
    for (final p in store.products) {
      p.isDeleted = true;
    }
    await expectLater(repo.deleteBrand(1), _conflict('kullanılıyor'));
    final brand = await repo.createBrand('Bos');
    await repo.deleteBrand(brand.id);
    expect(store.brands, hasLength(3));
  });

  test('alt kategorisi olan silinemez, kendi altina tasinamaz', () async {
    final parent = await repo.createCategory(const CategoryDraft(name: 'Üst'));
    final child = await repo
        .createCategory(CategoryDraft(name: 'Alt', parentId: parent.id));
    await expectLater(
        repo.deleteCategory(parent.id), _conflict('alt kategorisi var'));
    try {
      await repo.updateCategory(
          parent.id, CategoryDraft(name: 'Üst', parentId: child.id),
          rowVersion: parent.rowVersion);
      fail('400 beklenirdi');
    } catch (e) {
      expect(apiFieldErrors(e).keys, ['parentId']);
    }
  });

  test('eski surum 409', () async {
    await repo.updateBrand(1, 'Yeni', rowVersion: '1');
    await expectLater(repo.updateBrand(1, 'Baska', rowVersion: '1'),
        _conflict('başka bir işlemle değişti'));
  });

  test('ad kurallari', () {
    expect(CatalogNameRules.brandName('  '), 'Marka adı zorunludur.');
    expect(CatalogNameRules.brandName('a' * 101), isNotNull);
    expect(CatalogNameRules.categoryName('A > B'), contains('>'));
    expect(CatalogNameRules.sortOrder('10001'), isNotNull);
  });

  test('eylemden sonra listeler tazelenir, silinen marka filtresi kalkar',
      () async {
    final container = ProviderContainer(overrides: [
      ...signedOut(),
      catalogAdminRepositoryProvider.overrideWithValue(repo),
      productRepositoryProvider
          .overrideWithValue(FakeProductRepository(store: store)),
    ]);
    addTearDown(container.dispose);
    final actions = container.read(catalogAdminActionsProvider);
    expect(await container.read(brandsProvider.future), hasLength(3));

    await actions.saveBrand('Yeni');
    final brands = await container.read(brandsProvider.future);
    expect(brands, hasLength(4));

    final id = brands.firstWhere((b) => b.name == 'Yeni').id;
    container.read(selectedBrandProvider.notifier).state = id;
    await actions.deleteBrand(id);
    expect(container.read(selectedBrandProvider), isNull);
    expect(await container.read(brandsProvider.future), hasLength(3));
  });
}
