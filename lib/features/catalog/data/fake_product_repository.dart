import '../domain/product.dart';
import '../domain/product_repository.dart';

/// Ornek verilerle calisir. Varsayilan secim (USE_FAKE_API=true);
/// backend olmadan gelistirme ve testler icin.
class FakeProductRepository implements ProductRepository {
  static const List<Product> _products = [
    Product(barcode: '8690000000011', name: 'Nemlendirici Yüz Kremi 50 ml', brand: 'Örnek Marka A', category: 'Cilt Bakımı', priceKurus: 8990, vatRate: 20, unitsPerCase: 24),
    Product(barcode: '8690000000028', name: 'Yüz Temizleme Jeli 200 ml', brand: 'Örnek Marka A', category: 'Cilt Bakımı', priceKurus: 6450, vatRate: 20, unitsPerCase: 24),
    Product(barcode: '8690000000035', name: 'Güneş Kremi SPF 50 100 ml', brand: 'Örnek Marka B', category: 'Cilt Bakımı', priceKurus: 14900, vatRate: 20, unitsPerCase: 12),
    Product(barcode: '8690000000042', name: 'Şampuan Onarıcı 400 ml', brand: 'Örnek Marka C', category: 'Saç Bakımı', priceKurus: 5490, vatRate: 20, unitsPerCase: 12),
    Product(barcode: '8690000000059', name: 'Saç Kremi 350 ml', brand: 'Örnek Marka C', category: 'Saç Bakımı', priceKurus: 4990, vatRate: 20, unitsPerCase: 12),
    Product(barcode: '8690000000066', name: 'Maskara Hacim Veren', brand: 'Örnek Marka D', category: 'Makyaj', priceKurus: 11900, vatRate: 20, unitsPerCase: 6),
    Product(barcode: '8690000000073', name: 'Ruj Mat Kırmızı', brand: 'Örnek Marka D', category: 'Makyaj', priceKurus: 9900, vatRate: 20, unitsPerCase: 6),
    Product(barcode: '8690000000080', name: 'Deodorant Erkek 150 ml', brand: 'Örnek Marka E', category: 'Kişisel Bakım', priceKurus: 5990, vatRate: 20, unitsPerCase: 24),
  ];

  @override
  Future<List<Product>> getProducts() async => _products;

  @override
  Future<Product?> getByBarcode(String barcode) async {
    for (final product in _products) {
      if (product.barcode == barcode) return product;
    }
    return null;
  }
}
