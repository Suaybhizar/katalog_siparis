import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/connection_status.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../catalog/domain/price_source.dart';
import '../../catalog/domain/product.dart';
import '../domain/order_line.dart';

/// Sepet satiri: eklendigi andaki urun ozeti (ad, KDV, koli ici, fiyat) ve
/// adet (D-044). Katalog sayfali oldugu icin urun bilgisi sepette tutulur;
/// listede o an yuklu olmayan urun sepetten dusmez.
class CartItem {
  const CartItem({required this.product, required this.quantity});

  final Product product;
  final int quantity;

  CartItem copyWith({Product? product, int? quantity}) => CartItem(
      product: product ?? this.product, quantity: quantity ?? this.quantity);
}

class CartState {
  const CartState({this.items = const {}, this.prices = const AsyncData(null)});

  /// Barkod -> satir. Ekleme sirasi korunur (Dart Map'i sirali).
  final Map<String, CartItem> items;

  /// Musteri degisince fiyatlarin sunucudan yenilenmesi: yukleniyor,
  /// tamam veya hata. Fiyatlar guncel degilken siparis gonderilmez.
  final AsyncValue<void> prices;

  bool get isEmpty => items.isEmpty;
  bool get isNotEmpty => items.isNotEmpty;
  int quantityOf(String barcode) => items[barcode]?.quantity ?? 0;

  CartState copyWith(
          {Map<String, CartItem>? items, AsyncValue<void>? prices}) =>
      CartState(
        items: items ?? this.items,
        prices: prices ?? this.prices,
      );
}

/// Fiyat sunucuda cozulur (D-032). Sepet, eklenen urunun o anki (secili
/// musteriye gore) fiyatini tutar; musteri degisince tum satirlarin fiyati
/// tek istekte yenilenir (GET /products?barcodes=...). Siparis toplamini
/// yine sunucu hesaplar (Faz 5); buradaki tutar onizlemedir.
class CartController extends Notifier<CartState> {
  /// Sunucu siniri satir basina 100.000 adet; alan 5 hane kabul eder.
  static const maxQuantity = 99999;

  /// Her yenilemede artar; geciken eski yanit yeni musterinin fiyatini ezmesin.
  int _refreshGeneration = 0;
  Future<void> _lastRefresh = Future.value();

  @override
  CartState build() {
    ref.listen(pricingCustomerIdProvider, (previous, next) {
      if (previous != next) _lastRefresh = refreshPrices();
    });
    // Cevrimdisiyken eklenen urunlerin fiyati eskimis olabilir.
    ref.listen(connectionProvider, (_, online) {
      if (online) _lastRefresh = refreshPrices();
    });
    return const CartState();
  }

  /// Son fiyat yenilemesi bitince tamamlanir (testler ve gonderim oncesi).
  Future<void> get pricesSettled => _lastRefresh;

  void add(Product product, {int quantity = 1}) {
    final current = state.items[product.barcode];
    _put(
      product.barcode,
      CartItem(product: product, quantity: (current?.quantity ?? 0) + quantity),
    );
  }

  void decrement(String barcode) =>
      setQuantity(barcode, state.quantityOf(barcode) - 1);

  /// 0 veya alti satiri siler. Sepette olmayan barkod yok sayilir.
  void setQuantity(String barcode, int quantity) {
    final current = state.items[barcode];
    if (current == null) return;
    _put(barcode, current.copyWith(quantity: quantity));
  }

  void remove(String barcode) => setQuantity(barcode, 0);

  void clear() {
    ref.invalidate(cartNoteProvider);
    _refreshGeneration++;
    state = const CartState();
  }

  /// Satirlarin fiyatini secili musteriye gore sunucudan yeniler.
  /// Yanitta olmayan urun (pasif/silinmis) eski bilgisiyle kalir; siparis
  /// sirasinda sunucu reddeder (Faz 5).
  Future<void> refreshPrices() async {
    final generation = ++_refreshGeneration;
    if (state.isEmpty) {
      state = state.copyWith(prices: const AsyncData(null));
      return;
    }

    state = state.copyWith(prices: const AsyncLoading());
    try {
      final fresh = await ref.read(productRepositoryProvider).getByBarcodes(
            state.items.keys,
            customerId: ref.read(pricingCustomerIdProvider),
          );
      if (generation != _refreshGeneration) return;
      final byBarcode = {for (final p in fresh) p.barcode: p};
      state = CartState(
        items: Map.unmodifiable({
          for (final entry in state.items.entries)
            entry.key: byBarcode[entry.key] == null
                ? entry.value
                : entry.value.copyWith(product: byBarcode[entry.key]),
        }),
      );
    } catch (error, stackTrace) {
      if (generation != _refreshGeneration) return;
      state = state.copyWith(prices: AsyncError(error, stackTrace));
    }
  }

  void _put(String barcode, CartItem item) {
    final next = Map<String, CartItem>.of(state.items);
    if (item.quantity <= 0) {
      next.remove(barcode);
    } else {
      next[barcode] =
          item.copyWith(quantity: item.quantity.clamp(1, maxQuantity));
    }
    if (next.isEmpty) ref.invalidate(cartNoteProvider);
    state = state.copyWith(items: Map.unmodifiable(next));
  }
}

/// Siparis notu. Ekranda degil burada durur: fiyatlar yenilenirken not alani
/// gecici olarak kalkar, yazilan kaybolmasin.
final cartNoteProvider = StateProvider<String>((ref) {
  ref.watch(catalogSessionProvider);
  return '';
});

final cartProvider =
    NotifierProvider<CartController, CartState>(CartController.new);

/// Sepetteki toplam adet, Sepet sekmesindeki rozet icin.
final cartQuantityProvider = Provider<int>((ref) {
  return ref
      .watch(cartProvider)
      .items
      .values
      .fold(0, (sum, item) => sum + item.quantity);
});

/// Sepet satiri: siparis satiri + fiyatin kaynagi (ozel, liste, genel).
class CartLine {
  const CartLine({required this.line, required this.priceSource});

  final OrderLine line;
  final PriceSource priceSource;
}

/// Sepet satirlari. Fiyatlar yenilenirken yukleniyor, yenilenemezse hata;
/// ikisinde de siparis gonderilemez (eski musterinin fiyati gitmesin).
final cartLinesProvider = Provider<AsyncValue<List<CartLine>>>((ref) {
  final cart = ref.watch(cartProvider);
  return cart.prices.whenData((_) => [
        for (final item in cart.items.values)
          CartLine(
            priceSource: item.product.priceSource,
            line: OrderLine(
              barcode: item.product.barcode,
              productName: item.product.name,
              unitsPerCase: item.product.unitsPerCase ?? 1,
              quantity: item.quantity,
              unitPriceKurus: item.product.priceKurus,
              vatRate: item.product.vatRate,
            ),
          ),
      ]);
});

final cartTotalsProvider = Provider<OrderTotals>((ref) {
  final lines = ref.watch(cartLinesProvider).valueOrNull ?? const [];
  return OrderTotals.of(lines.map((l) => l.line));
});
