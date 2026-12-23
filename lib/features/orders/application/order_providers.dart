import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_controller.dart';
import '../../customers/application/customer_providers.dart';
import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../data/api_order_repository.dart';
import '../data/fake_order_repository.dart';
import '../domain/order.dart';
import '../domain/order_action_exception.dart';
import '../domain/order_repository.dart';
import '../domain/order_status.dart';
import 'cart_controller.dart';

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  if (Env.useFakeApi) {
    // Kullanici okunur, izlenmez: oturum degisince bellekteki siparisler kalsin.
    return FakeOrderRepository(
        currentUser: () => ref.read(currentUserProvider));
  }
  return ApiOrderRepository(ref.watch(dioProvider));
});

final ordersProvider = FutureProvider<List<Order>>((ref) {
  return ref.watch(orderRepositoryProvider).getOrders();
});

final orderByIdProvider = FutureProvider.family<Order?, String>((ref, id) {
  // Siparis listesi yenilenince detay da yenilensin.
  ref.watch(ordersProvider);
  return ref.watch(orderRepositoryProvider).getOrder(id);
});

/// Sepeti siparise cevirir. Durum (yukleniyor/hata) arayuzde dugmeyi
/// kilitlemek ve hata gostermek icin AsyncValue olarak tutulur.
class OrderSubmitController extends AutoDisposeAsyncNotifier<Order?> {
  @override
  Future<Order?> build() async => null;

  Future<Order?> submit({String? note}) async {
    final customer = ref.read(selectedCustomerProvider);
    if (customer == null) {
      throw StateError('Önce müşteri seçin.');
    }
    final lines = ref.read(cartLinesProvider).valueOrNull ?? const [];
    if (lines.isEmpty) {
      throw StateError('Sepet boş.');
    }

    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final order = await ref.read(orderRepositoryProvider).submitOrder(
            customerId: customer.id,
            customerName: customer.name,
            lines: [for (final l in lines) l.line],
            note: (note?.trim().isEmpty ?? true) ? null : note!.trim(),
          );
      ref.read(cartProvider.notifier).clear();
      ref.invalidate(ordersProvider);
      return order;
    });
    return state.valueOrNull;
  }
}

final orderSubmitProvider =
    AsyncNotifierProvider.autoDispose<OrderSubmitController, Order?>(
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
      await ref.read(orderRepositoryProvider).changeStatus(arg, to, note: note);
      // Detay ordersProvider'i izler; ikisi birlikte yenilenir.
      ref.invalidate(ordersProvider);
    });
    return !state.hasError;
  }
}

final orderStatusControllerProvider = AsyncNotifierProvider.autoDispose
    .family<OrderStatusController, void, String>(OrderStatusController.new);

/// Durum degisikligi hatasinin kullaniciya gosterilecek metni.
String orderActionErrorMessage(Object error) =>
    error is OrderActionException ? error.message : apiErrorMessage(error);
