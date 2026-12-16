import '../../../core/barcode/ean13.dart';
import '../domain/catalog_filters.dart';

/// Ornek katalog: backend seed verisiyle (SeedData.cs) ayni 30 urun, marka,
/// kategori ve fiyat kurali. Sahte mod ile gercek API ayni gorunsun diye.
abstract final class FakeCatalogData {
  static const brands = [
    Brand(id: 1, name: 'Örnek Marka A'),
    Brand(id: 2, name: 'Örnek Marka B'),
    Brand(id: 3, name: 'Örnek Marka C'),
  ];

  static const categories = [
    Category(id: 1, name: 'Cilt Bakımı', sortOrder: 1),
    Category(id: 2, name: 'Saç Bakımı', sortOrder: 2),
    Category(id: 3, name: 'Makyaj', sortOrder: 3),
    Category(id: 4, name: 'Kişisel Bakım', sortOrder: 4),
    Category(id: 5, name: 'Güneş Bakımı', parentId: 1, sortOrder: 1),
  ];

  /// (No, ad, marka id, kategori id, genel fiyat kurus, koli ici).
  static const List<(int, String, int, int, int, int)> rows = [
    (1, 'Nemlendirici Yüz Kremi 50 ml', 1, 1, 8990, 24),
    (2, 'Yüz Temizleme Jeli 200 ml', 1, 1, 6450, 24),
    (3, 'Güneş Kremi SPF 50 100 ml', 2, 5, 14900, 12),
    (4, 'Şampuan Onarıcı 400 ml', 3, 2, 5490, 12),
    (5, 'Saç Kremi 350 ml', 3, 2, 4990, 12),
    (6, 'Maskara Hacim Veren', 2, 3, 11900, 6),
    (7, 'Ruj Mat Kırmızı', 2, 3, 9900, 6),
    (8, 'Deodorant Erkek 150 ml', 1, 4, 5990, 24),
    (9, 'Göz Çevresi Kremi 15 ml', 1, 1, 13450, 12),
    (10, 'Tonik Gül Suyu 250 ml', 1, 1, 4275, 24),
    (11, 'Yüz Maskesi Kil 75 ml', 2, 1, 7800, 12),
    (12, 'Peeling Jel 150 ml', 2, 1, 6990, 12),
    (13, 'Güneş Spreyi SPF 30 200 ml', 2, 5, 18990, 12),
    (14, 'Güneş Sonrası Losyon 200 ml', 2, 5, 9950, 12),
    (15, 'Çocuk Güneş Kremi SPF 50+ 100 ml', 2, 5, 16400, 12),
    (16, 'Şampuan Kepeğe Karşı 400 ml', 3, 2, 5790, 12),
    (17, 'Saç Maskesi Keratin 300 ml', 3, 2, 8490, 12),
    (18, 'Saç Spreyi Ekstra Güçlü 250 ml', 3, 2, 6240, 12),
    (19, 'Jöle Islak Görünüm 250 ml', 3, 2, 3890, 24),
    (20, 'Saç Boyası Kestane', 3, 2, 7490, 12),
    (21, 'Fondöten Açık Ton 30 ml', 2, 3, 15900, 6),
    (22, 'Göz Kalemi Siyah', 2, 3, 4490, 12),
    (23, 'Allık Pembe', 2, 3, 8900, 6),
    (24, 'Oje Kırmızı 10 ml', 2, 3, 2990, 24),
    (25, 'Makyaj Temizleme Suyu 400 ml', 1, 3, 7250, 12),
    (26, 'Deodorant Kadın 150 ml', 1, 4, 5990, 24),
    (27, 'Duş Jeli Lavanta 500 ml', 1, 4, 4790, 12),
    (28, 'Sıvı Sabun 1 L', 1, 4, 3995, 12),
    (29, 'El Kremi 75 ml', 1, 4, 3490, 24),
    (30, 'Diş Macunu Beyazlatıcı 75 ml', 3, 4, 4450, 24),
  ];

  /// Seed ile ayni barkod: 8690000000NN + kontrol hanesi (No 1 -> 8690000000012).
  static String barcodeOf(int no) =>
      ean13WithCheckDigit('8690000000${no.toString().padLeft(2, '0')}');

  /// Bayi listesindeki urun sayisi ve indirim (seed: ilk 15 urun, %10).
  static const dealerListProductCount = 15;

  /// Bayi listesine bagli ornek musteriler (FakeCustomerRepository).
  static const dealerListCustomers = {'C001', 'C003'};

  /// Musteriye ozel fiyatlar: musteri -> urun No -> kurus.
  static const specialPrices = {
    'C001': {1: 7500, 4: 4500},
    'C002': {7: 8900, 6: 11000},
  };

  /// %10 indirim, kurusa yarim yukari yuvarlama (sunucudaki AwayFromZero).
  static int dealerPrice(int generalKurus) => (generalKurus * 90 + 50) ~/ 100;

  /// Musterinin ozel fiyatlari (barkod -> kurus).
  static Map<String, int> specialPricesOf(String? customerId) => {
        for (final e
            in (specialPrices[customerId] ?? const <int, int>{}).entries)
          barcodeOf(e.key): e.value,
      };

  /// Musterinin liste fiyatlari (barkod -> kurus); listesi yoksa bos.
  static Map<String, int> listPricesOf(String? customerId) =>
      dealerListCustomers.contains(customerId)
          ? {
              for (final r in rows.take(dealerListProductCount))
                barcodeOf(r.$1): dealerPrice(r.$5),
            }
          : const {};
}
