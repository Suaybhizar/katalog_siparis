import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/paging/paged_controller.dart';
import '../../../core/paging/paged_result.dart';
import '../domain/deleted_customer.dart';
import 'customer_providers.dart';

/// Sahte ve API müşteri depoları bu arayüzü de uygular.
final deletedCustomerRepositoryProvider = Provider<DeletedCustomerRepository>(
  (ref) =>
      ref.watch(remoteCustomerRepositoryProvider) as DeletedCustomerRepository,
);

final deletedCustomerSearchProvider =
    StateProvider.autoDispose<String>((ref) => '');

/// Silinmiş müşteriler, en son silinen önce.
class DeletedCustomersController extends PagedListController<DeletedCustomer> {
  @override
  void watchInputs() {
    ref.watch(deletedCustomerRepositoryProvider);
    ref.watch(deletedCustomerSearchProvider);
  }

  @override
  Future<PagedResult<DeletedCustomer>> load(int page) =>
      ref.read(deletedCustomerRepositoryProvider).getDeletedCustomers(
            search: ref.read(deletedCustomerSearchProvider).trim(),
            page: page,
          );

  @override
  Object keyOf(DeletedCustomer item) => item.id;
}

final deletedCustomersProvider = AsyncNotifierProvider.autoDispose<
    DeletedCustomersController,
    PagedState<DeletedCustomer>>(DeletedCustomersController.new);
