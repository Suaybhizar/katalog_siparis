import 'customer_query.dart';

/// Arayuz domain katmaninda: application katmani veri kaynagini bilmez,
/// testte Fake uygulama kullanilir.
///
/// Sunucu kullaniciya gore filtreler: bayi yalnizca kendini, satis temsilcisi
/// yalnizca atanmis musterilerini gorur (D-036). Istemci bunu tekrar etmez.
abstract interface class CustomerRepository {
  Future<CustomerPage> getCustomers(CustomerQuery query);
}
