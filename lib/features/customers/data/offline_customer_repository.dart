import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/network/offline_fallback.dart';
import '../../../core/text/turkish_text.dart';
import '../domain/customer.dart';
import '../domain/customer_detail.dart';
import '../domain/customer_query.dart';
import '../domain/customer_repository.dart';

/// Musteri listesini baglanti yokken cihazdan okur (temsilcinin atanmis
/// musterileri, bayinin kendi kaydi). Diger islemler hep sunucuya gider.
class OfflineFirstCustomerRepository implements CustomerRepository {
  OfflineFirstCustomerRepository(this._remote, this._db, this._fallback);

  final CustomerRepository _remote;
  final AppDatabase _db;
  final OfflineFallback _fallback;

  static const emptyMessage = 'Müşteri listesi internetsiz kullanılamaz.';

  @override
  Future<CustomerPage> getCustomers(CustomerQuery query) => _fallback.read(
        remote: () => _remote.getCustomers(query),
        local: () => _localCustomers(query),
      );

  Future<CustomerPage> _localCustomers(CustomerQuery query) async {
    final rows = await (_db.select(_db.offlineCustomers)
          ..orderBy([(c) => OrderingTerm.asc(c.position)]))
        .get();
    // Admin ve Personel'e musteri indirilmez: "musteri yok" yaniltici olurdu.
    if (rows.isEmpty) throw const OfflineDataException(emptyMessage);

    final term = normalizeForSearch(query.search);
    final matches = [
      for (final c in rows)
        if (term.isEmpty ||
            [c.name, c.code, c.city ?? '']
                .any((v) => normalizeForSearch(v).contains(term)))
          Customer(id: c.id, code: c.code, name: c.name, city: c.city),
    ];
    return CustomerPage(
      items: matches
          .skip((query.page - 1) * query.pageSize)
          .take(query.pageSize)
          .toList(),
      page: query.page,
      pageSize: query.pageSize,
      totalCount: matches.length,
    );
  }

  @override
  Future<CustomerDetail> getCustomer(String id) => _remote.getCustomer(id);

  @override
  Future<CustomerDetail> createCustomer(CustomerDraft draft) =>
      _remote.createCustomer(draft);

  @override
  Future<CustomerDetail> updateCustomer(String id, CustomerDraft draft,
          {required String rowVersion}) =>
      _remote.updateCustomer(id, draft, rowVersion: rowVersion);

  @override
  Future<void> deleteCustomer(String id) => _remote.deleteCustomer(id);

  @override
  Future<List<LookupOption>> getPriceListOptions() =>
      _remote.getPriceListOptions();

  @override
  Future<List<LookupOption>> getSalesRepOptions() =>
      _remote.getSalesRepOptions();
}
