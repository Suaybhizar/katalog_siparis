import 'product.dart';

/// Urun verisinin nereden geldigini (ornek veri, API, ileride yerel
/// veritabani) bilmeyen sozlesme. Uygulama katmani yalnizca bunu gorur.
abstract interface class ProductRepository {
  Future<List<Product>> getProducts();

  /// Barkodla tek urun. Urun yoksa null.
  Future<Product?> getByBarcode(String barcode);
}
