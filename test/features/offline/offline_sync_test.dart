import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/database/app_database.dart';
import 'package:katalog_siparis/core/database/offline_fallback_provider.dart';
import 'package:katalog_siparis/core/network/connection_status.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/domain/catalog_filters.dart';
import 'package:katalog_siparis/features/catalog/domain/product_query.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/customers/domain/customer_query.dart';
import 'package:katalog_siparis/features/offline/application/offline_sync.dart';

import '../../helpers/auth_overrides.dart';
import '../../helpers/offline_overrides.dart';

/// Baglantisi testten kesilebilen "sunucu".
class _Server extends FakeProductRepository {
  _Server(this.network);

  final TestNetwork network;

  /// Urunler indikten sonra kesilir.
  bool failOnCategories = false;
  Completer<void>? gate;

  @override
  Future<ProductPage> getProducts(ProductQuery query) async {
    await network.probe();
    await gate?.future;
    return super.getProducts(query);
  }

  @override
  Future<List<Category>> getCategories() async {
    await network.probe();
    if (failOnCategories) throw connectionError();
    return super.getCategories();
  }
}

class _Customers extends FakeCustomerRepository {
  _Customers(this.network);

  final TestNetwork network;

  @override
  Future<CustomerPage> getCustomers(CustomerQuery query) async {
    await network.probe();
    return super.getCustomers(query);
  }
}

void main() {
  late AppDatabase db;
  late TestNetwork network;
  late _Server server;
  var now = DateTime.utc(2026, 12, 26, 10);

  setUp(() {
    db = memoryDatabase();
    network = TestNetwork();
    server = _Server(network);
    now = DateTime.utc(2026, 12, 26, 10);
  });
  tearDown(() => db.close());

  Future<ProviderContainer> start(UserRole role) async {
    final all = [
      for (final c in FakeCustomerRepository.sampleCustomers) c.customer,
    ];
    final container = ProviderContainer(overrides: [
      ...signedInAs(role),
      ...offlineOverrides(
          db, network, RepositoryOfflineCustomerSource(server, [all[2]])),
      remoteProductRepositoryProvider.overrideWithValue(server),
      remoteCustomerRepositoryProvider.overrideWithValue(_Customers(network)),
      clockProvider.overrideWithValue(() => now),
    ]);
    addTearDown(container.dispose);
    container.listen(offlineSyncProvider, (_, __) {}, fireImmediately: true);
    await container.read(authControllerProvider.future);
    await _settle();
    return container;
  }

  test('giriste iner; internet yokken katalog ve musteri cihazdan', () async {
    var container = await start(UserRole.salesRep);
    expect(container.read(offlineSyncProvider).syncedAt, now);

    // Uygulama kapanip internetsiz acildi.
    container.dispose();
    network.online = false;
    container = await start(UserRole.salesRep);
    final catalog = await container.read(catalogProvider.future);
    expect(catalog.totalCount, greaterThan(0));
    final customers = await container
        .read(customerRepositoryProvider)
        .getCustomers(const CustomerQuery());
    expect(customers.items.single.id, 'C003');
  });

  test('bayinin kendi musteri kaydi da iner', () async {
    final container = await start(UserRole.dealer);
    network.online = false;
    await container.read(ownCustomerProvider.notifier).load();
    expect(container.read(selectedCustomerProvider)?.id,
        demoUser(UserRole.dealer).customerId);
  });

  for (final role in [UserRole.admin, UserRole.staff]) {
    test('${role.name}: musteri ve musteri fiyati inmez', () async {
      await start(role);
      expect(await db.select(db.offlineProducts).get(), isNotEmpty);
      expect(await db.select(db.offlineCustomers).get(), isEmpty);
      expect(await db.select(db.offlineCustomerPrices).get(), isEmpty);
    });
  }

  test('yarida kesilen indirme eski veriyi bozmaz', () async {
    final container = await start(UserRole.salesRep);
    final before = await db.select(db.offlineProducts).get();

    server.failOnCategories = true;
    now = now.add(const Duration(hours: 2));
    await container.read(offlineSyncProvider.notifier).syncIfStale();

    final state = container.read(offlineSyncProvider);
    expect(state.error, isNotNull);
    expect(state.syncedAt, DateTime.utc(2026, 12, 26, 10));
    expect(await db.select(db.offlineProducts).get(), before);
  });

  test('taze veri yeniden indirilmez', () async {
    final container = await start(UserRole.salesRep);
    server.failOnCategories = true;
    now = now.add(const Duration(minutes: 30));
    await container.read(offlineSyncProvider.notifier).syncIfStale();
    expect(container.read(offlineSyncProvider).error, isNull);
  });

  test('cikista silinir', () async {
    final container = await start(UserRole.salesRep);
    await container.read(authControllerProvider.notifier).signOut();
    await _settle();
    expect(await db.select(db.offlineProducts).get(), isEmpty);
    expect(await db.select(db.offlineCustomerPrices).get(), isEmpty);
    expect(await readOfflineSync(db), isNull);
  });

  test('baska kullanici oncekinin verisini gormez', () async {
    (await start(UserRole.salesRep)).dispose();
    network.online = false;
    final container = await start(UserRole.dealer);
    container.read(connectionProvider.notifier).reportOffline();
    await expectLater(
        container
            .read(productRepositoryProvider)
            .getProducts(const ProductQuery()),
        throwsA(anything));
    expect(await db.select(db.offlineProducts).get(), isEmpty);
  });

  test('indirme surerken cikilirsa veri yazilmaz', () async {
    final gate = server.gate = Completer<void>();
    final container = await start(UserRole.salesRep);
    await container.read(authControllerProvider.notifier).signOut();
    gate.complete();
    await _settle();
    expect(await db.select(db.offlineProducts).get(), isEmpty);
    expect(await readOfflineSync(db), isNull);
  });
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 150));
