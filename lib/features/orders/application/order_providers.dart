import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../customers/application/customer_providers.dart';
import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../data/api_order_repository.dart';
import '../data/fake_order_repository.dart';
import '../domain/order.dart';
import '../domain/order_repository.dart';
import 'cart_controller.dart';

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  if (Env.useFakeApi) return FakeOrderRepository();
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
