import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../catalog/application/catalog_providers.dart';
import '../../catalog/domain/product.dart';
import '../../customers/application/customer_providers.dart';
import '../../customers/domain/customer_pricing.dart';
import '../domain/order_line.dart';

/// Sepet yalnizca barkod -> koli sayisi tutar. Fiyat burada saklanmaz:
/// secili musteriye gore cartLinesProvider'da hesaplanir, boylece musteri
/// degisince sepetteki fiyatlar kendiliginden guncellenir.
class CartController extends Notifier<Map<String, int>> {
  static const maxCases = 9999;

  @override
  Map<String, int> build() => const {};

  int casesOf(String barcode) => state[barcode] ?? 0;

  void add(String barcode, {int cases = 1}) =>
      setCases(barcode, casesOf(barcode) + cases);

  void decrement(String barcode) => setCases(barcode, casesOf(barcode) - 1);

  /// 0 veya alti satiri siler. Ekleme sirasi korunur (Dart Map'i sirali).
  void setCases(String barcode, int cases) {
    final next = Map<String, int>.of(state);
    if (cases <= 0) {
      next.remove(barcode);
    } else {
      next[barcode] = cases.clamp(1, maxCases);
    }
    state = Map.unmodifiable(next);
  }

  void remove(String barcode) => setCases(barcode, 0);

  void clear() => state = const {};
}

final cartProvider =
    NotifierProvider<CartController, Map<String, int>>(CartController.new);

/// Sepetteki koli sayisi, sayfa basligindaki rozet icin.
final cartCaseCountProvider = Provider<int>((ref) {
  return ref.watch(cartProvider).values.fold(0, (sum, c) => sum + c);
});

/// Sepet satiri: siparis satiri + fiyatin kaynagi (ozel, liste, genel).
class CartLine {
  const CartLine({required this.line, required this.priceSource});

  final OrderLine line;
  final PriceSource priceSource;
}

/// Urunun secili musteriye gore KDV haric birim fiyati.
final productPriceProvider =
    Provider.family<ResolvedPrice, Product>((ref, product) {
  final pricing =
      ref.watch(customerPricingProvider).valueOrNull ?? CustomerPricing.general;
  return pricing.resolve(product.barcode, product.priceKurus);
});

final cartLinesProvider = Provider<AsyncValue<List<CartLine>>>((ref) {
  final cart = ref.watch(cartProvider);
  final products = ref.watch(productsProvider);
  final pricing = ref.watch(customerPricingProvider);

  if (products.isLoading || pricing.isLoading) {
    return const AsyncLoading();
  }
  if (products.hasError) {
    return AsyncError(products.error!, products.stackTrace!);
  }
  if (pricing.hasError) {
    return AsyncError(pricing.error!, pricing.stackTrace!);
  }

  final byBarcode = {for (final p in products.requireValue) p.barcode: p};
  final resolver = pricing.requireValue;
  final lines = <CartLine>[];
  for (final entry in cart.entries) {
    final product = byBarcode[entry.key];
    if (product == null) continue; // katalogdan kaldirilmis urun
    final price = resolver.resolve(product.barcode, product.priceKurus);
    lines.add(CartLine(
      priceSource: price.source,
      line: OrderLine(
        barcode: product.barcode,
        productName: product.name,
        unitsPerCase: product.unitsPerCase ?? 1,
        caseCount: entry.value,
        unitPriceKurus: price.unitPriceKurus,
        vatRate: product.vatRate,
      ),
    ));
  }
  return AsyncData(lines);
});

final cartTotalsProvider = Provider<OrderTotals>((ref) {
  final lines = ref.watch(cartLinesProvider).valueOrNull ?? const [];
  return OrderTotals.of(lines.map((l) => l.line));
});
