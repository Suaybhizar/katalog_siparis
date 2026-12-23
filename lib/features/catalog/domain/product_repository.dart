import 'dart:typed_data';

import 'catalog_filters.dart';
import 'product.dart';
import 'product_query.dart';

/// Urun verisinin nereden geldigini (ornek veri, API, ileride yerel
/// veritabani) bilmeyen sozlesme. Uygulama katmani yalnizca bunu gorur.
abstract interface class ProductRepository {
  /// Sayfali, filtreli liste. Fiyatlar [ProductQuery.customerId]'ye gore cozulur.
  Future<ProductPage> getProducts(ProductQuery query);

  /// Barkodla tek urun. Urun yoksa (veya pasifse) null.
  Future<Product?> getByBarcode(String barcode, {String? customerId});

  /// Verilen barkodlarin guncel bilgisi ve fiyati (sepet icin). Bulunamayan
  /// barkod sonucta yer almaz.
  Future<List<Product>> getByBarcodes(
    Iterable<String> barcodes, {
    String? customerId,
  });

  Future<List<Brand>> getBrands();

  Future<List<Category>> getCategories();

  /// Urunun gorselini yukler veya degistirir; yeni gorsel adresini dondurur.
  Future<String> uploadImage(String barcode, Uint8List bytes);
}
