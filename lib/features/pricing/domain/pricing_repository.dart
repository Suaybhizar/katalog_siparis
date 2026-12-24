import '../../../core/paging/paged_result.dart';
import 'customer_price.dart';
import 'price_list.dart';

/// Fiyat listesi yonetimi. Okuma Admin ve Personel, yazma yalnizca Admin
/// (sunucu 403 doner). Hatalar API'nin ProblemDetails hatalari olarak gelir
/// (404, 409 eski surum/varsayilan/atanmis liste, 400 alan hatalari).
abstract interface class PricingRepository {
  /// Tum listeler (varsayilan once). Liste sayisi azdir; sayfalar toplanir.
  Future<List<PriceList>> getPriceLists();

  Future<PriceList> getPriceList(int id);

  /// [draft.isDefault] true ise eski varsayilan ayni islemde birakilir.
  Future<PriceList> createPriceList(PriceListDraft draft);

  Future<PriceList> updatePriceList(
    int id,
    PriceListDraft draft, {
    required String rowVersion,
  });

  /// Varsayilan veya aktif musteriye atanmis liste silinemez (409).
  Future<void> deletePriceList(int id);

  Future<PagedResult<PriceListItem>> getItems(
    int listId, {
    String search = '',
    int page = 1,
    int pageSize = 30,
  });

  /// Ekler veya gunceller.
  Future<PriceListItem> upsertItem(int listId, int productId, int priceKurus);

  Future<void> deleteItem(int listId, int productId);

  /// Musteriye ozel fiyatlar (yalnizca admin; bayi kendi fiyatini
  /// katalogda gorur). Musteri gorunmuyorsa 404.
  Future<PagedResult<CustomerPrice>> getCustomerPrices(
    String customerId, {
    String search = '',
    int page = 1,
    int pageSize = 30,
  });

  /// Ekler veya gunceller.
  Future<CustomerPrice> upsertCustomerPrice(
    String customerId,
    int productId,
    int priceKurus,
  );

  /// Silinince urun fiyati liste onceligine doner.
  Future<void> deleteCustomerPrice(String customerId, int productId);

  /// Fiyat girilecek urunu arar (ad, marka, barkod; Turkce harf duyarsiz).
  Future<List<ProductOption>> searchProducts(String term);
}
