import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_data.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/domain/price_source.dart';
import 'package:katalog_siparis/features/catalog/domain/product.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/orders/application/cart_controller.dart';
import 'package:katalog_siparis/features/orders/application/order_providers.dart';
import 'package:katalog_siparis/features/orders/domain/order_status.dart';

import '../../helpers/fake_api.dart';

final _cream =
    FakeCatalogData.barcodeOf(1); // genel 89,90; koli 24; C001'e ozel 75,00
final _mascara =
    FakeCatalogData.barcodeOf(6); // genel 119,00; koli 6; bayi listesi 107,10

/// getByBarcodes hata verebilen sahte repository.
class _FlakyRepository extends FakeProductRepository {
  bool fail = false;
  int barcodeCalls = 0;

  @override
  Future<List<Product>> getByBarcodes(Iterable<String> barcodes,
      {String? customerId}) {
    barcodeCalls++;
    if (fail) throw Exception('ağ yok');
    return super.getByBarcodes(barcodes, customerId: customerId);
  }
}

void main() {
  late _FlakyRepository repo;
  late ProviderContainer container;

  setUp(() {
    repo = _FlakyRepository();
    container = ProviderContainer(
      overrides: [
        ...fakeApi(),
        productRepositoryProvider.overrideWithValue(repo),
      ],
    );
  });
  tearDown(() => container.dispose());

  CartController cart() => container.read(cartProvider.notifier);
  Map<String, int> quantities() => {
        for (final e in container.read(cartProvider).items.entries)
          e.key: e.value.quantity,
      };
  Future<Product> product(String barcode) async =>
      (await repo.getByBarcode(barcode,
          customerId: container.read(pricingCustomerIdProvider)))!;
  Future<void> selectFirstCustomer() async {
    // C001: ornek katalogda ozel ve bayi listesi fiyati olan musteri.
    container.read(selectedCustomerProvider.notifier).state =
        FakeCustomerRepository.sampleCustomers.first.customer;
    await cart().pricesSettled;
  }

  test('Ekle, artir, azalt ve sifirda sil', () async {
    final cream = await product(_cream);
    cart().add(cream);
    cart().add(cream);
    expect(quantities(), {_cream: 2});

    cart().decrement(_cream);
    cart().decrement(_cream);
    expect(container.read(cartProvider).isEmpty, isTrue);
  });

  test('Adet elle girilebilir ve sinirlanir; sepette olmayan yok sayilir',
      () async {
    cart().add(await product(_cream));
    cart().setQuantity(_cream, 5);
    expect(quantities()[_cream], 5);
    cart().setQuantity(_cream, 100000);
    expect(quantities()[_cream], CartController.maxQuantity);

    cart().setQuantity(_mascara, 3);
    expect(quantities().containsKey(_mascara), isFalse);
  });

  test('Sepet urun ozetini tutar; katalog listesi gerekmez', () async {
    cart().add(await product(_cream), quantity: 48);

    final line = container.read(cartLinesProvider).requireValue.single.line;
    expect(line.productName, 'Nemlendirici Yüz Kremi 50 ml');
    expect(line.unitPriceKurus, 8990);
    expect(line.quantity, 48);
  });

  test('Musteri degisince sepet fiyatlari tek istekte yenilenir', () async {
    cart().add(await product(_cream), quantity: 48);
    cart().add(await product(_mascara), quantity: 6);

    await selectFirstCustomer(); // C001: kremde ozel, maskarada bayi listesi

    final lines = container.read(cartLinesProvider).requireValue;
    expect(repo.barcodeCalls, 1);
    expect(lines[0].line.unitPriceKurus, 7500);
    expect(lines[0].priceSource, PriceSource.special);
    expect(lines[1].line.unitPriceKurus, 10710);
    expect(lines[1].priceSource, PriceSource.priceList);
    // 48 x 75,00 + 6 x 107,10 = 3.600,00 + 642,60
    expect(container.read(cartTotalsProvider).netKurus, 360000 + 64260);

    // Musteri kaldirilinca genel fiyata doner.
    container.read(selectedCustomerProvider.notifier).state = null;
    await cart().pricesSettled;
    expect(
        container.read(cartLinesProvider).requireValue[0].line.unitPriceKurus,
        8990);
  });

  test('Fiyat yenilenemezse sepet hata durumunda kalir, tekrar denenir',
      () async {
    cart().add(await product(_cream));
    repo.fail = true;
    await selectFirstCustomer();

    expect(container.read(cartLinesProvider).hasError, isTrue);
    expect(container.read(cartTotalsProvider).netKurus, 0,
        reason: 'eski musterinin fiyatiyla toplam gosterilmez');

    repo.fail = false;
    await cart().refreshPrices();
    expect(
        container
            .read(cartLinesProvider)
            .requireValue
            .single
            .line
            .unitPriceKurus,
        7500);
  });

  test('Bos sepette musteri degisince istek gitmez', () async {
    await selectFirstCustomer();
    expect(repo.barcodeCalls, 0);
    expect(container.read(cartLinesProvider).requireValue, isEmpty);
  });

  test('Siparis gonderilince fiyat kopyalanir ve sepet bosalir', () async {
    await selectFirstCustomer();
    cart().add(await product(_cream));
    final customer = container.read(selectedCustomerProvider)!;

    final sub = container.listen(orderSubmitProvider, (_, __) {});
    final order =
        await container.read(orderSubmitProvider.notifier).submit(note: ' ');
    sub.close();

    expect(order, isNotNull);
    expect(order!.status, OrderStatus.submitted);
    expect(order.customerName, customer.name);
    expect(order.lines.single.unitPriceKurus, 7500);
    expect(order.note, isNull);
    expect(container.read(cartProvider).isEmpty, isTrue);

    final orders = await container.read(ordersProvider.future);
    expect(orders.items.single.id, order.id);
  });
}
