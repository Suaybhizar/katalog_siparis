import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_controller.dart';
import '../../catalog/application/catalog_providers.dart'
    show catalogSessionProvider;
import '../../customers/application/customer_providers.dart';
import '../../users/application/user_providers.dart';
import '../../users/data/fake_user_repository.dart';
import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../../../core/network/connection_status.dart';
import '../data/api_order_repository.dart';
import '../data/fake_order_repository.dart';
import '../domain/order.dart';
import '../domain/order_action_exception.dart';
import '../domain/order_line.dart';
import '../domain/order_repository.dart';
import '../domain/order_status.dart';
import '../domain/order_summary.dart';
import '../domain/pending_order.dart';
import 'cart_controller.dart';
import 'pending_order_providers.dart';

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  if (Env.useFakeApi) {
    // Kullanici okunur, izlenmez: oturum degisince bellekteki siparisler kalsin.
    return FakeOrderRepository(
      currentUser: () => ref.read(currentUserProvider),
      permissionGrantedBy: (user) => switch (ref.read(userRepositoryProvider)) {
        FakeUserRepository(:final users) => users
            .where((u) => u.id == user.id)
            .firstOrNull
            ?.orderPermission
            ?.grantedByName,
        _ => null,
      },
    );
  }
  return ApiOrderRepository(ref.watch(dioProvider));
});

/// Yuklenmis siparis sayfalari.
class OrdersState {
  const OrdersState({
    required this.items,
    required this.page,
    required this.totalCount,
    required this.hasMore,
    this.loadingMore = false,
    this.loadMoreError,
  });

  factory OrdersState.first(OrderPage page) => OrdersState(
        items: page.items,
        page: page.page,
        totalCount: page.totalCount,
        hasMore: page.hasMore,
      );

  final List<OrderSummary> items;
  final int page;
  final int totalCount;
  final bool hasMore;
  final bool loadingMore;

  /// Sonraki sayfa yuklenemediyse; liste yerinde kalir.
  final Object? loadMoreError;

  OrdersState copyWith({bool? loadingMore, Object? loadMoreError}) =>
      OrdersState(
        items: items,
        page: page,
        totalCount: totalCount,
        hasMore: hasMore,
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreError: loadMoreError,
      );

  /// Arada yeni siparis gelip kayarsa tekrar eden kayit atlanir.
  OrdersState append(OrderPage next) {
    final seen = {for (final o in items) o.id};
    return OrdersState(
      items: [...items, ...next.items.where((o) => seen.add(o.id))],
      page: next.page,
      totalCount: next.totalCount,
      hasMore: next.hasMore,
    );
  }
}

/// Siparis listesinin durum filtresi; null = tumu. Kullanici degisince
/// sifirlanir.
final orderStatusFilterProvider = StateProvider<OrderStatus?>((ref) {
  ref.watch(catalogSessionProvider);
  return null;
});

/// Sayfali siparis listesi (ilk sayfa, loadMore, refresh).
class OrdersController extends AsyncNotifier<OrdersState> {
  static const pageSize = 20;

  /// Her build'de artar; geciken loadMore yaniti eski listeye aitse atilir.
  int _generation = 0;

  @override
  Future<OrdersState> build() async {
    _generation++;
    ref.watch(catalogSessionProvider);
    final page = await ref.watch(orderRepositoryProvider).getOrders(
        page: 1,
        pageSize: pageSize,
        status: ref.watch(orderStatusFilterProvider));
    return OrdersState.first(page);
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null ||
        state.isLoading ||
        !current.hasMore ||
        current.loadingMore) {
      return;
    }

    final generation = _generation;
    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final next = await ref.read(orderRepositoryProvider).getOrders(
          page: current.page + 1,
          pageSize: pageSize,
          status: ref.read(orderStatusFilterProvider));
      if (generation != _generation) return;
      state = AsyncData(current.append(next));
    } catch (error) {
      if (generation != _generation) return;
      state = AsyncData(current.copyWith(loadMoreError: error));
    }
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }
}

final ordersProvider =
    AsyncNotifierProvider<OrdersController, OrdersState>(OrdersController.new);

final orderByIdProvider = FutureProvider.family<Order?, String>((ref, id) {
  // Liste yenilenince detay da yenilensin; loadMore detayi etkilemez.
  ref.watch(ordersProvider.select((s) => s.isLoading));
  return ref.watch(orderRepositoryProvider).getOrder(id);
});

/// Sepeti siparise cevirir. Durum (yukleniyor/hata) arayuzde dugmeyi
/// kilitlemek ve hata gostermek icin AsyncValue olarak tutulur.
///
/// autoDispose degil: fiyatlar yenilenirken sepet ozeti ekrandan kalkar; anahtar
/// kaybolsaydi yanitsiz kalan siparis ikinci kez acilabilirdi.
class OrderSubmitController extends AsyncNotifier<Order?> {
  /// Gonderim basarili olana kadar ayni kalir: ag hatasindan sonra tekrar
  /// denemede sunucu ayni siparisi iki kez acmaz.
  String? _key;
  String? _signature;

  /// build() asenkron oldugu icin ilk durum da 'yukleniyor' sayilir;
  /// bu yuzden istek durumu ayri bayrakla izlenir.
  bool _submitting = false;

  /// Son gonderim, baglanti olmadigi icin kuyruga mi alindi?
  bool get queued => _queued;
  bool _queued = false;

  @override
  Future<Order?> build() async => null;

  /// Siparisi gonderir. Baglanti yoksa ve rol izin veriyorsa ayni anahtarla
  /// kuyruga alir: null doner ve [queued] true olur (D-051).
  Future<Order?> submit({String? note}) async {
    if (_submitting) return null;
    final customer = ref.read(selectedCustomerProvider);
    if (customer == null) {
      throw StateError('Önce müşteri seçin.');
    }
    final lines = ref.read(cartLinesProvider).valueOrNull ?? const [];
    if (lines.isEmpty) {
      throw StateError('Sepet boş.');
    }
    final trimmedNote = (note?.trim().isEmpty ?? true) ? null : note!.trim();
    final userId = ref.read(currentUserProvider)?.id;

    // Sepet, musteri veya not degistiyse yeni bir gonderimdir.
    final signature = [
      userId,
      customer.id,
      trimmedNote ?? '',
      for (final l in lines) '${l.line.barcode}x${l.line.quantity}',
    ].join('|');
    if (_key == null || signature != _signature) {
      _key = generateIdempotencyKey();
      _signature = signature;
    }
    final key = _key!;

    Future<void> enqueue({required bool maybeSent}) async {
      final orderLines = [for (final l in lines) l.line];
      await ref.read(pendingOrderStoreProvider)!.add(PendingOrder(
            idempotencyKey: key,
            userId: userId!,
            customerId: customer.id,
            customerName: customer.name,
            note: trimmedNote,
            createdAt: ref.read(clockProvider)().toUtc(),
            lines: orderLines,
            expectedTotalKurus: OrderTotals.of(orderLines).grossKurus,
            maybeSent: maybeSent,
          ));
      _queued = true;
    }

    _submitting = true;
    _queued = false;
    final canQueue = ref.read(canQueueOrdersProvider);
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      Order? order;
      if (canQueue && !ref.read(connectionProvider)) {
        await enqueue(maybeSent: false);
      } else {
        try {
          order = await ref.read(orderRepositoryProvider).submitOrder(
                customerId: customer.id,
                customerName: customer.name,
                lines: [for (final l in lines) l.line],
                idempotencyKey: key,
                note: trimmedNote,
              );
        } catch (error) {
          if (!canQueue || !isConnectionError(error)) rethrow;
          await enqueue(maybeSent: true);
        }
      }
      _key = null;
      _signature = null;
      // Istek surerken baska kullanici girdiyse sepet artik onundur.
      if (ref.read(currentUserProvider)?.id != userId) return null;
      ref.read(cartProvider.notifier).clear();
      ref.invalidate(ordersProvider);
      return order;
    });
    _submitting = false;
    return state.valueOrNull;
  }
}

/// 32 onaltilik karakter (128 bit), guvenli rastgele.
String generateIdempotencyKey() {
  final random = Random.secure();
  return [
    for (var i = 0; i < 16; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}

final orderSubmitProvider =
    AsyncNotifierProvider<OrderSubmitController, Order?>(
  OrderSubmitController.new,
);

/// Siparis durumunu degistirir. Istek surerken dugmeler kilitlenir (cift
/// tiklamada ikinci istek zaten 409 alir, ama hic gitmemesi daha iyi).
class OrderStatusController
    extends AutoDisposeFamilyAsyncNotifier<void, String> {
  @override
  Future<void> build(String arg) async {}

  /// Basariliysa true; hata `state` icinde kalir.
  Future<bool> change(OrderStatus to, {String? note}) async {
    if (state.isLoading) return false;
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      try {
        await ref
            .read(orderRepositoryProvider)
            .changeStatus(arg, to, note: note);
      } finally {
        // Detay ordersProvider'i izler; ikisi birlikte yenilenir. Hatada da
        // yenilenir: siparis bu arada ilerlediyse eski dugmeler kalmasin.
        ref.invalidate(ordersProvider);
      }
    });
    return !state.hasError;
  }
}

final orderStatusControllerProvider = AsyncNotifierProvider.autoDispose
    .family<OrderStatusController, void, String>(OrderStatusController.new);

/// Durum degisikligi hatasinin kullaniciya gosterilecek metni.
String orderActionErrorMessage(Object error) =>
    error is OrderActionException ? error.message : apiErrorMessage(error);
