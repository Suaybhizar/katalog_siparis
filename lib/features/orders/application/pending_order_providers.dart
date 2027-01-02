import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database_provider.dart';
import '../../../core/network/api_error.dart';
import '../../../core/network/connection_status.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/user_role.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../customers/application/customer_providers.dart';
import '../../customers/domain/customer.dart';
import '../../customers/domain/customer_query.dart';
import '../data/pending_order_store.dart';
import '../domain/order_action_exception.dart';
import '../domain/pending_order.dart';
import '../domain/price_changed_exception.dart';
import 'cart_controller.dart';
import 'order_providers.dart';

final pendingOrderStoreProvider = Provider<PendingOrderStore?>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db == null ? null : PendingOrderStore(db);
});

/// Baglanti yokken siparisi kuyruga alabilir mi? Yalnizca fiyati cihaza inen
/// roller: temsilci ve bayi (kullanici karari, D-051).
final canQueueOrdersProvider = Provider<bool>((ref) {
  final role = ref.watch(currentUserProvider)?.role;
  return ref.watch(pendingOrderStoreProvider) != null &&
      (role == UserRole.salesRep || role == UserRole.dealer);
});

/// Oturumdaki kullanicinin bekleyen siparisleri, eskiden yeniye.
final pendingOrdersProvider = StreamProvider<List<PendingOrder>>((ref) {
  final store = ref.watch(pendingOrderStoreProvider);
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (store == null || userId == null) return Stream.value(const []);
  return store.watch(userId);
});

/// Kullanicinin karar vermesi gereken siparis sayisi (sekme rozeti).
final pendingActionCountProvider = Provider<int>((ref) =>
    (ref.watch(pendingOrdersProvider).valueOrNull ?? const [])
        .where((o) => o.needsAction)
        .length);

class PendingSendState {
  const PendingSendState({this.sending = false, this.sentCount = 0});

  final bool sending;

  /// Uygulama acildigindan beri kuyruktan gonderilen siparis sayisi; artinca
  /// kullaniciya haber verilir.
  final int sentCount;
}

/// Kuyrugu sirayla gonderir; ayni anda tek gonderim calisir.
class PendingOrderSender extends Notifier<PendingSendState> {
  Future<void>? _running;

  @override
  PendingSendState build() => const PendingSendState();

  PendingOrderStore get _store => ref.read(pendingOrderStoreProvider)!;

  /// Bekleyenleri gonderir. Hata firlatmaz; sonuc siparisin durumundadir.
  Future<void> flush() => _running ??= _flush().whenComplete(() {
        _running = null;
      });

  Future<void> _flush() async {
    final store = ref.read(pendingOrderStoreProvider);
    final userId = ref.read(currentUserProvider)?.id;
    if (store == null || userId == null) return;
    final waiting = [
      for (final o in await store.list(userId))
        if (!o.needsAction) o,
    ];
    if (waiting.isEmpty) return;

    // Once yoklanir: bosa giden deneme siparisi "ulasmis olabilir" yapip
    // silinemez hale getirirdi.
    await ref.read(connectionProvider.notifier).check();
    if (!ref.read(connectionProvider)) return;

    state = PendingSendState(sending: true, sentCount: state.sentCount);
    try {
      for (final order in waiting) {
        // Siparis, onu giren kullanicinin oturumunda gider.
        if (ref.read(currentUserProvider)?.id != userId) break;
        if (!await _send(store, order)) break;
      }
    } finally {
      state = PendingSendState(sentCount: state.sentCount);
    }
  }

  /// false: siradakiler de denenmesin (baglanti veya oturum yok).
  Future<bool> _send(PendingOrderStore store, PendingOrder order) async {
    // Istekten once yazilir: uygulama yanit gelmeden kapanirsa siparisin
    // acilmis olabilecegi unutulmasin.
    await store.update(order.copyWith(maybeSent: true));
    try {
      await ref.read(orderRepositoryProvider).submitOrder(
            customerId: order.customerId,
            customerName: order.customerName,
            lines: order.lines,
            idempotencyKey: order.idempotencyKey,
            note: order.note,
            expectedTotalKurus: order.expectedTotalKurus,
          );
    } on PriceChangedException catch (e) {
      await store.update(order.copyWith(
        status: PendingOrderStatus.priceChanged,
        serverTotalKurus: () => e.currentTotalKurus,
        maybeSent: false,
      ));
      return true;
    } on OrderActionException catch (e) {
      await _reject(store, order, e.message);
      return true;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == null) return false; // yanit yok: acilmis olabilir
      if (status >= 500) return true; // belirsiz; siradaki denenebilir
      if (status == 401 || status == 408 || status == 429) {
        // Bu istek islenmedi; onceki denemenin belirsizligi surer.
        await store.update(order);
        return false;
      }
      await _reject(store, order, apiErrorMessage(e));
      return true;
    } catch (_) {
      return false; // yanit okunamadi: ayni anahtarla yeniden denenir
    }
    await store.remove(order.idempotencyKey);
    state = PendingSendState(sending: true, sentCount: state.sentCount + 1);
    ref.invalidate(ordersProvider);
    return true;
  }

  Future<void> _reject(
          PendingOrderStore store, PendingOrder order, String message) =>
      store.update(order.copyWith(
        status: PendingOrderStatus.rejected,
        message: () => message,
        maybeSent: false,
      ));

  /// Kullanici yeni toplami onayladi. Bu arada fiyat yine degisirse sunucu
  /// yine reddeder ve yeniden sorulur.
  Future<void> approveNewTotal(PendingOrder order) async {
    final total = order.serverTotalKurus;
    if (total == null) return;
    await _store.update(order.copyWith(
      status: PendingOrderStatus.waiting,
      expectedTotalKurus: total,
      serverTotalKurus: () => null,
    ));
    // Suren gonderim eski listeyle calisiyor olabilir.
    await _running;
    await flush();
  }

  Future<void> delete(PendingOrder order) async {
    if (!order.canDelete) return;
    await _store.remove(order.idempotencyKey);
  }

  /// Siparisi duzeltilmek uzere sepete tasir (sepettekilerin yerine gecer) ve
  /// kuyruktan cikarir. Artik satilmayan urunlerin adlarini dondurur.
  Future<List<String>> moveToCart(PendingOrder order) async {
    final customer = await _customerOf(order);
    final products = await ref.read(productRepositoryProvider).getByBarcodes(
          order.lines.map((l) => l.barcode),
          customerId: customer.id,
        );
    final byBarcode = {for (final p in products) p.barcode: p};

    final cart = ref.read(cartProvider.notifier)..clear();
    ref.read(selectedCustomerProvider.notifier).state = customer;
    ref.read(cartNoteProvider.notifier).state = order.note ?? '';
    final missing = <String>[];
    for (final line in order.lines) {
      final product = byBarcode[line.barcode];
      if (product == null) {
        missing.add(line.productName);
      } else {
        cart.add(product, quantity: line.quantity);
      }
    }
    if (missing.length == order.lines.length) {
      ref.invalidate(cartNoteProvider);
    }
    await _store.remove(order.idempotencyKey);
    return missing;
  }

  Future<Customer> _customerOf(PendingOrder order) async {
    final selected = ref.read(selectedCustomerProvider);
    if (selected?.id == order.customerId) return selected!;
    final repository = ref.read(customerRepositoryProvider);
    for (var page = 1;; page++) {
      final result = await repository.getCustomers(CustomerQuery(
          activeOnly: true, page: page, pageSize: CustomerQuery.maxPageSize));
      for (final c in result.items) {
        if (c.id == order.customerId) return c;
      }
      if (!result.hasMore) {
        throw const OrderActionException(
            'Müşteri artık listenizde yok; sipariş sepete alınamadı.');
      }
    }
  }
}

final pendingOrderSenderProvider =
    NotifierProvider<PendingOrderSender, PendingSendState>(
        PendingOrderSender.new);
