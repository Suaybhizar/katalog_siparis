import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/customer_detail.dart';
import 'customer_providers.dart';

/// Yonetim ekranlari (yalnizca admin). Arayuzdeki rol kontrolu gorunum
/// icindir; sunucu admin olmayana 403 doner.

/// Musteri ayrintisi. Ekran kapaninca bellekten atilir; her acilista sunucu
/// goruntulemeyi denetim kaydina yazar (KVKK).
final customerDetailProvider =
    FutureProvider.autoDispose.family<CustomerDetail, String>((ref, id) {
  return ref.watch(customerRepositoryProvider).getCustomer(id);
});

final priceListOptionsProvider =
    FutureProvider.autoDispose<List<LookupOption>>((ref) {
  return ref.watch(customerRepositoryProvider).getPriceListOptions();
});

final salesRepOptionsProvider =
    FutureProvider.autoDispose<List<LookupOption>>((ref) {
  return ref.watch(customerRepositoryProvider).getSalesRepOptions();
});

/// Ekleme, guncelleme ve silme. Basarili islemden sonra musteri listeleri
/// ve (varsa) secili musteri tazelenir. Hatalar cagirana olduğu gibi
/// iletilir (409/400 ekranda ayrica ele alinir).
class CustomerAdminActions {
  CustomerAdminActions(this._ref);

  final Ref _ref;

  Future<CustomerDetail> save(
    CustomerDraft draft, {
    CustomerDetail? existing,
  }) async {
    final repository = _ref.read(customerRepositoryProvider);
    final saved = existing == null
        ? await repository.createCustomer(draft)
        : await repository.updateCustomer(existing.id, draft,
            rowVersion: existing.rowVersion);
    _refreshLists();
    _ref.invalidate(customerDetailProvider(saved.id));

    // Secili musteri degistiyse (ad, liste, aktiflik) secim de guncellenir.
    final selected = _ref.read(selectedCustomerProvider);
    if (selected?.id == saved.id) {
      _ref.read(selectedCustomerProvider.notifier).state =
          saved.isActive ? saved.toSummary() : null;
    }
    return saved;
  }

  Future<void> delete(String id) async {
    await _ref.read(customerRepositoryProvider).deleteCustomer(id);
    _refreshLists();
    if (_ref.read(selectedCustomerProvider)?.id == id) {
      _ref.read(selectedCustomerProvider.notifier).state = null;
    }
  }

  void _refreshLists() {
    for (final scope in CustomerListScope.values) {
      _ref.invalidate(customerListProvider(scope));
    }
  }
}

final customerAdminActionsProvider =
    Provider<CustomerAdminActions>(CustomerAdminActions.new);
