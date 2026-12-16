import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../../../core/text/turkish_text.dart';
import '../data/api_customer_repository.dart';
import '../data/fake_customer_repository.dart';
import '../domain/customer.dart';
import '../domain/customer_repository.dart';

final customerRepositoryProvider = Provider<CustomerRepository>((ref) {
  if (Env.useFakeApi) return FakeCustomerRepository();
  return ApiCustomerRepository(ref.watch(dioProvider));
});

final customersProvider = FutureProvider<List<Customer>>((ref) {
  return ref.watch(customerRepositoryProvider).getCustomers();
});

final customerSearchQueryProvider = StateProvider<String>((ref) => '');

final filteredCustomersProvider = Provider<AsyncValue<List<Customer>>>((ref) {
  final customers = ref.watch(customersProvider);
  final query = normalizeForSearch(ref.watch(customerSearchQueryProvider));
  return customers.whenData(
    (list) => query.isEmpty
        ? list
        : list
            .where((c) =>
                normalizeForSearch(c.name).contains(query) ||
                normalizeForSearch(c.city).contains(query) ||
                (c.taxNumber?.contains(query) ?? false))
            .toList(),
  );
});

/// Siparisin verilecegi musteri. Katalog ve sepet fiyatlari buna gore
/// sunucuda cozulur; secilmezse genel fiyat.
final selectedCustomerProvider = StateProvider<Customer?>((ref) => null);
