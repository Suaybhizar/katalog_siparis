import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:katalog_siparis/core/database/app_database.dart';
import 'package:katalog_siparis/core/database/app_database_provider.dart';
import 'package:katalog_siparis/core/network/connection_status.dart';
import 'package:katalog_siparis/features/catalog/domain/price_source.dart';
import 'package:katalog_siparis/features/catalog/domain/product_query.dart';
import 'package:katalog_siparis/features/catalog/domain/product_repository.dart';
import 'package:katalog_siparis/features/customers/domain/customer.dart';
import 'package:katalog_siparis/features/offline/application/offline_sync.dart';
import 'package:katalog_siparis/features/offline/domain/offline_customer.dart';

AppDatabase memoryDatabase() {
  // Her test kendi veritabanini acar.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return AppDatabase(NativeDatabase.memory());
}

DioException connectionError() => DioException(
      requestOptions: RequestOptions(path: '/'),
      type: DioExceptionType.connectionError,
    );

DioException timeoutError() => DioException(
      requestOptions: RequestOptions(path: '/'),
      type: DioExceptionType.receiveTimeout,
    );

DioException serverError(int status, [String? title]) {
  final request = RequestOptions(path: '/');
  return DioException(
    requestOptions: request,
    type: DioExceptionType.badResponse,
    response: Response(
      requestOptions: request,
      statusCode: status,
      data: {if (title != null) 'title': title},
    ),
  );
}

/// Testin acip kapattigi "internet".
class TestNetwork {
  bool online = true;

  Future<void> probe() async {
    if (!online) throw connectionError();
  }
}

/// Sunucunun yapacagi gibi, genel fiyattan ayrilan satirlari cikarir.
class RepositoryOfflineCustomerSource implements OfflineCustomerSource {
  RepositoryOfflineCustomerSource(this.products, this.customers);

  final ProductRepository products;
  final List<Customer> customers;

  @override
  Future<List<OfflineCustomer>> getAll() async => [
        for (final c in customers)
          OfflineCustomer(
            id: c.id,
            code: c.code,
            name: c.name,
            city: c.city,
            prices: [
              for (final p in (await products.getProducts(ProductQuery(
                      customerId: c.id, pageSize: ProductQuery.maxPageSize)))
                  .items)
                if (p.priceSource != PriceSource.general)
                  OfflinePrice(
                    barcode: p.barcode,
                    priceKurus: p.priceKurus,
                    source: p.priceSource,
                  ),
            ],
          ),
      ];
}

List<Override> offlineOverrides(
  AppDatabase db,
  TestNetwork network,
  OfflineCustomerSource customers,
) =>
    [
      appDatabaseProvider.overrideWithValue(db),
      connectionProbeProvider.overrideWithValue(network.probe),
      offlineCustomerSourceProvider.overrideWithValue(customers),
    ];
