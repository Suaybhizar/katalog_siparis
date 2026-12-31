import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:katalog_siparis/core/database/app_database_provider.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/data/fake_auth_repository.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_admin_providers.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/application/product_admin_providers.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_admin_repository.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_admin_repository.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/imports/application/import_providers.dart';
import 'package:katalog_siparis/features/imports/data/fake_import_repository.dart';
import 'package:katalog_siparis/features/orders/application/order_providers.dart';
import 'package:katalog_siparis/features/orders/data/fake_order_repository.dart';
import 'package:katalog_siparis/features/pricing/application/pricing_providers.dart';
import 'package:katalog_siparis/features/pricing/data/fake_pricing_repository.dart';
import 'package:katalog_siparis/features/reports/application/report_providers.dart';
import 'package:katalog_siparis/features/reports/data/fake_report_repository.dart';
import 'package:katalog_siparis/features/users/application/user_providers.dart';
import 'package:katalog_siparis/features/users/data/fake_user_repository.dart';

/// Uygulamayi ornek veriyle calistirir. Varsayilan mod gercek API oldugu icin
/// (Env.useFakeApi) testler sahte depolari acikca ister.
/// Testin kendi depolari bu listeden sonra yazilir; son yazilan gecerlidir.
List<Override> fakeApi() => [
      appDatabaseProvider.overrideWithValue(null),
      authRepositoryProvider.overrideWith((ref) => FakeAuthRepository()),
      remoteProductRepositoryProvider.overrideWith((ref) =>
          FakeProductRepository(store: ref.watch(fakeCatalogStoreProvider))),
      productAdminRepositoryProvider.overrideWith((ref) =>
          FakeProductAdminRepository(ref.watch(fakeCatalogStoreProvider))),
      catalogAdminRepositoryProvider.overrideWith((ref) =>
          FakeCatalogAdminRepository(ref.watch(fakeCatalogStoreProvider))),
      remoteCustomerRepositoryProvider
          .overrideWith((ref) => FakeCustomerRepository()),
      pricingRepositoryProvider.overrideWith((ref) => FakePricingRepository()),
      orderRepositoryProvider.overrideWith((ref) => FakeOrderRepository(
          currentUser: () => ref.read(currentUserProvider))),
      reportRepositoryProvider.overrideWith(
          (ref) => FakeReportRepository(clock: ref.watch(reportClockProvider))),
      importRepositoryProvider.overrideWith((ref) => FakeImportRepository()),
      userRepositoryProvider.overrideWith((ref) => FakeUserRepository(
          currentUserId: () => ref.read(currentUserProvider)?.id)),
    ];
