import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';
import 'package:katalog_siparis/features/customers/data/fake_customer_repository.dart';
import 'package:katalog_siparis/features/customers/domain/customer_pricing.dart';
import 'package:katalog_siparis/features/orders/application/cart_controller.dart';
import 'package:katalog_siparis/features/orders/application/order_providers.dart';
import 'package:katalog_siparis/features/orders/domain/order_status.dart';

const _cream = '8690000000011'; // genel 89,90 TL, koli ici 24
const _mascara = '8690000000066'; // genel 119,00 TL, koli ici 6

void main() {
  late ProviderContainer container;

  setUp(() => container = ProviderContainer());
  tearDown(() => container.dispose());

  CartController cart() => container.read(cartProvider.notifier);

  test('Ekle, artir, azalt ve sifirda sil', () {
    cart().add(_cream);
    cart().add(_cream);
    expect(container.read(cartProvider), {_cream: 2});

    cart().decrement(_cream);
    cart().decrement(_cream);
    expect(container.read(cartProvider), isEmpty);
  });

  test('Koli sayisi elle girilebilir ve sinirlanir', () {
    cart().setCases(_cream, 5);
    expect(container.read(cartProvider)[_cream], 5);
    cart().setCases(_cream, 100000);
    expect(container.read(cartProvider)[_cream], CartController.maxCases);
  });

  test('Musteri degisince sepet fiyatlari yeniden hesaplanir', () async {
    cart().setCases(_cream, 2);
    cart().setCases(_mascara, 1);

    await container.read(customerPricingProvider.future);
    await _settle(container);
    var lines = container.read(cartLinesProvider).requireValue;
    expect(lines.first.line.unitPriceKurus, 8990);
    expect(lines.first.line.quantity, 48);

    // Bayi listesi + maskarada ozel fiyat.
    final customers = await FakeCustomerRepository().getCustomers();
    container.read(selectedCustomerProvider.notifier).state = customers.first;
    await container.read(customerPricingProvider.future);
    await _settle(container);

    lines = container.read(cartLinesProvider).requireValue;
    expect(lines[0].line.unitPriceKurus, 8290);
    expect(lines[0].priceSource, PriceSource.priceList);
    expect(lines[1].line.unitPriceKurus, 10500);
    expect(lines[1].priceSource, PriceSource.special);

    // 48 x 82,90 + 6 x 105,00 = 3.979,20 + 630,00
    expect(container.read(cartTotalsProvider).netKurus, 397920 + 63000);
  });

  test('Siparis gonderilince fiyat kopyalanir ve sepet bosalir', () async {
    final customers = await FakeCustomerRepository().getCustomers();
    container.read(selectedCustomerProvider.notifier).state = customers.first;
    cart().setCases(_cream, 1);
    await container.read(customerPricingProvider.future);
    await _settle(container);

    final sub = container.listen(orderSubmitProvider, (_, __) {});
    final order =
        await container.read(orderSubmitProvider.notifier).submit(note: ' ');
    sub.close();

    expect(order, isNotNull);
    expect(order!.status, OrderStatus.submitted);
    expect(order.customerName, customers.first.name);
    expect(order.lines.single.unitPriceKurus, 8290);
    expect(order.note, isNull);
    expect(container.read(cartProvider), isEmpty);

    final orders = await container.read(ordersProvider.future);
    expect(orders.single.id, order.id);
  });
}

Future<void> _settle(ProviderContainer container) async {
  await container.read(productsProvider.future);
}
