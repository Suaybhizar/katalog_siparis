import 'customer_detail.dart';
import 'customer_query.dart';

/// Arayuz domain katmaninda: application katmani veri kaynagini bilmez,
/// testte Fake uygulama kullanilir.
///
/// Sunucu kullaniciya gore filtreler: bayi yalnizca kendini, satis temsilcisi
/// yalnizca atanmis musterilerini gorur (D-036). Istemci bunu tekrar etmez.
/// Ekleme, guncelleme ve silme yalnizca admin icindir (sunucu 403 doner).
abstract interface class CustomerRepository {
  Future<CustomerPage> getCustomers(CustomerQuery query);

  /// Ayrinti; yoksa veya gorulemiyorsa hata (404).
  Future<CustomerDetail> getCustomer(String id);

  /// Ekler. Silinmis bir musterinin kodu verilirse sunucu kaydi geri getirir.
  Future<CustomerDetail> createCustomer(CustomerDraft draft);

  /// [rowVersion] son okunan surum; arada degistiyse 409.
  Future<CustomerDetail> updateCustomer(
    String id,
    CustomerDraft draft, {
    required String rowVersion,
  });

  /// Soft delete. Bagli aktif bayi kullanicisi varsa 409.
  Future<void> deleteCustomer(String id);

  /// Fiyat listesi secicisi icin.
  Future<List<LookupOption>> getPriceListOptions();

  /// Atanabilir (aktif) satis temsilcileri.
  Future<List<LookupOption>> getSalesRepOptions();
}
