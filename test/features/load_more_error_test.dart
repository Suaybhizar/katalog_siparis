import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/paging/paged_result.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/domain/product_query.dart';
import 'package:katalog_siparis/features/catalog/presentation/catalog_screen.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/customers/domain/customer.dart';
import 'package:katalog_siparis/features/customers/domain/customer_query.dart';
import 'package:katalog_siparis/features/customers/presentation/widgets/customer_list_view.dart';
import 'package:katalog_siparis/features/pricing/application/pricing_providers.dart';
import 'package:katalog_siparis/features/pricing/data/fake_pricing_repository.dart';
import 'package:katalog_siparis/features/pricing/domain/customer_price.dart';
import 'package:katalog_siparis/features/pricing/domain/price_list.dart';
import 'package:katalog_siparis/features/pricing/presentation/customer_prices_screen.dart';
import 'package:katalog_siparis/features/pricing/presentation/price_list_items_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';

/// Sonraki sayfa hata verince liste istegi kendiliginden yinelememeli:
/// aksi halde ekran acik kaldikca sunucuya durmadan istek gider.
int _failedPages = 0;

Never _fail() {
  _failedPages++;
  throw Exception('ağ yok');
}

class _Products extends FakeProductRepository {
  @override
  Future<ProductPage> getProducts(ProductQuery query) async =>
      query.page > 1 ? _fail() : super.getProducts(query);
}

class _Customers extends FakeCustomerRepository {
  _Customers()
      : super(customers: [
          for (var i = 0; i < 40; i++)
            FakeCustomer(Customer(id: '$i', code: 'K$i', name: 'Müşteri $i')),
        ]);

  @override
  Future<CustomerPage> getCustomers(CustomerQuery query) async =>
      query.page > 1 ? _fail() : super.getCustomers(query);
}

class _Pricing extends FakePricingRepository {
  @override
  Future<PagedResult<PriceListItem>> getItems(int listId,
          {String search = '', int page = 1, int pageSize = 30}) async =>
      page > 1 ? _fail() : super.getItems(listId, pageSize: 20);

  @override
  Future<PagedResult<CustomerPrice>> getCustomerPrices(String customerId,
          {String search = '', int page = 1, int pageSize = 30}) async =>
      page > 1 ? _fail() : super.getCustomerPrices(customerId, pageSize: 1);
}

void main() {
  final screens = <String, Widget>{
    'katalog': const CatalogScreen(),
    'musteriler': Scaffold(
      body: CustomerListView(
        scope: CustomerListScope.management,
        itemBuilder: (_, c) => ListTile(title: Text(c.name)),
      ),
    ),
    'fiyat listesi': const PriceListItemsScreen(priceListId: 1),
    'ozel fiyatlar': const CustomerPricesScreen(customerId: 'C001'),
  };

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    testWidgets('Sonraki sayfa hata verince bir kez denenir ($name)',
        (tester) async {
      _failedPages = 0;
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          ...fakeApi(),
          productRepositoryProvider.overrideWithValue(_Products()),
          customerRepositoryProvider.overrideWithValue(_Customers()),
          pricingRepositoryProvider.overrideWithValue(_Pricing()),
        ],
        child: MaterialApp(home: screen),
      ));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(_failedPages, 1);
      expect(find.text('Tekrar dene'), findsOneWidget);
    });
  }
}
