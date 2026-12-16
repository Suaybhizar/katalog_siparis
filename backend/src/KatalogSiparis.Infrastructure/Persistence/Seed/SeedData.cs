using KatalogSiparis.Domain.Common;
using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.Infrastructure.Persistence.Seed;

/// <summary>
/// Geliştirme ortamı örnek verisi. Saf veri: veritabanı bilmez, birim testle doğrulanır.
/// İlk 8 ürünün adı Flutter'daki FakeProductRepository ile aynıdır. Barkodlar geçerli EAN-13'tür;
/// Flutter örnek verisindeki barkodlar (8690000000011 vb.) kontrol hanesi geçersiz olduğu için son hanede farklıdır.
/// </summary>
internal static class SeedData
{
    public const string CategoryParentOfSun = "Cilt Bakımı";

    public static readonly string[] Brands = ["Örnek Marka A", "Örnek Marka B", "Örnek Marka C"];

    /// <summary>(Ad, üst kategori adı, sıra). Güneş Bakımı, Cilt Bakımı'nın alt kategorisidir.</summary>
    public static readonly (string Name, string? Parent, int SortOrder)[] Categories =
    [
        ("Cilt Bakımı", null, 1),
        ("Saç Bakımı", null, 2),
        ("Makyaj", null, 3),
        ("Kişisel Bakım", null, 4),
        ("Güneş Bakımı", CategoryParentOfSun, 1),
    ];

    public sealed record SeedProduct(int No, string Name, string Brand, string Category, decimal Price, int PackSize)
    {
        /// <summary>8690000000NN + kontrol hanesi; ör. No=1 → 8690000000012.</summary>
        public string Barcode => Ean13.WithCheckDigit($"8690000000{No:D2}");
    }

    public static readonly SeedProduct[] Products =
    [
        new(1, "Nemlendirici Yüz Kremi 50 ml", "Örnek Marka A", "Cilt Bakımı", 89.90m, 24),
        new(2, "Yüz Temizleme Jeli 200 ml", "Örnek Marka A", "Cilt Bakımı", 64.50m, 24),
        new(3, "Güneş Kremi SPF 50 100 ml", "Örnek Marka B", "Güneş Bakımı", 149.00m, 12),
        new(4, "Şampuan Onarıcı 400 ml", "Örnek Marka C", "Saç Bakımı", 54.90m, 12),
        new(5, "Saç Kremi 350 ml", "Örnek Marka C", "Saç Bakımı", 49.90m, 12),
        new(6, "Maskara Hacim Veren", "Örnek Marka B", "Makyaj", 119.00m, 6),
        new(7, "Ruj Mat Kırmızı", "Örnek Marka B", "Makyaj", 99.00m, 6),
        new(8, "Deodorant Erkek 150 ml", "Örnek Marka A", "Kişisel Bakım", 59.90m, 24),
        new(9, "Göz Çevresi Kremi 15 ml", "Örnek Marka A", "Cilt Bakımı", 134.50m, 12),
        new(10, "Tonik Gül Suyu 250 ml", "Örnek Marka A", "Cilt Bakımı", 42.75m, 24),
        new(11, "Yüz Maskesi Kil 75 ml", "Örnek Marka B", "Cilt Bakımı", 78.00m, 12),
        new(12, "Peeling Jel 150 ml", "Örnek Marka B", "Cilt Bakımı", 69.90m, 12),
        new(13, "Güneş Spreyi SPF 30 200 ml", "Örnek Marka B", "Güneş Bakımı", 189.90m, 12),
        new(14, "Güneş Sonrası Losyon 200 ml", "Örnek Marka B", "Güneş Bakımı", 99.50m, 12),
        new(15, "Çocuk Güneş Kremi SPF 50+ 100 ml", "Örnek Marka B", "Güneş Bakımı", 164.00m, 12),
        new(16, "Şampuan Kepeğe Karşı 400 ml", "Örnek Marka C", "Saç Bakımı", 57.90m, 12),
        new(17, "Saç Maskesi Keratin 300 ml", "Örnek Marka C", "Saç Bakımı", 84.90m, 12),
        new(18, "Saç Spreyi Ekstra Güçlü 250 ml", "Örnek Marka C", "Saç Bakımı", 62.40m, 12),
        new(19, "Jöle Islak Görünüm 250 ml", "Örnek Marka C", "Saç Bakımı", 38.90m, 24),
        new(20, "Saç Boyası Kestane", "Örnek Marka C", "Saç Bakımı", 74.90m, 12),
        new(21, "Fondöten Açık Ton 30 ml", "Örnek Marka B", "Makyaj", 159.00m, 6),
        new(22, "Göz Kalemi Siyah", "Örnek Marka B", "Makyaj", 44.90m, 12),
        new(23, "Allık Pembe", "Örnek Marka B", "Makyaj", 89.00m, 6),
        new(24, "Oje Kırmızı 10 ml", "Örnek Marka B", "Makyaj", 29.90m, 24),
        new(25, "Makyaj Temizleme Suyu 400 ml", "Örnek Marka A", "Makyaj", 72.50m, 12),
        new(26, "Deodorant Kadın 150 ml", "Örnek Marka A", "Kişisel Bakım", 59.90m, 24),
        new(27, "Duş Jeli Lavanta 500 ml", "Örnek Marka A", "Kişisel Bakım", 47.90m, 12),
        new(28, "Sıvı Sabun 1 L", "Örnek Marka A", "Kişisel Bakım", 39.95m, 12),
        new(29, "El Kremi 75 ml", "Örnek Marka A", "Kişisel Bakım", 34.90m, 24),
        new(30, "Diş Macunu Beyazlatıcı 75 ml", "Örnek Marka C", "Kişisel Bakım", 44.50m, 24),
    ];

    public const string DefaultPriceList = "Genel Liste";
    public const string DealerPriceList = "Bayi Listesi";

    /// <summary>Bayi listesinde genel fiyattan indirim oranı; ilk 15 ürün listede.</summary>
    public const decimal DealerDiscount = 0.10m;
    public const int DealerListProductCount = 15;

    /// <summary>(Kod, unvan, şehir, fiyat listesi adı; boşsa varsayılan liste).</summary>
    public static readonly (string Code, string Title, string City, string? PriceList)[] Customers =
    [
        ("C001", "Örnek Kozmetik Ltd. Şti.", "İstanbul", DealerPriceList),
        ("C002", "Deneme Parfümeri", "Ankara", DealerPriceList),
        ("C003", "Test Eczanesi", "İzmir", null),
        ("C004", "Örnek Market", "Bursa", null),
        ("C005", "Deneme Güzellik Merkezi", "Antalya", null),
    ];

    /// <summary>Müşteriye özel fiyatlar: (müşteri kodu, ürün no, fiyat).</summary>
    public static readonly (string Customer, int ProductNo, decimal Price)[] CustomerPrices =
    [
        ("C001", 1, 75.00m),
        ("C001", 4, 45.00m),
        ("C003", 3, 139.00m),
    ];

    /// <summary>Bayi kullanıcısının bağlı olduğu müşteri.</summary>
    public const string DealerCustomerCode = "C001";

    /// <summary>Satış temsilcisine atanan müşteriler.</summary>
    public static readonly string[] SalesRepCustomerCodes = ["C001", "C002", "C003"];

    /// <summary>Her rolden bir kullanıcı. Şifreler user-secrets'tan gelir; Admin ayrı şifre kullanır.</summary>
    public static readonly (string Email, string FullName, UserRole Role)[] Users =
    [
        ("admin@katalog.local", "Sistem Yöneticisi", UserRole.Admin),
        ("personel@katalog.local", "Örnek Personel", UserRole.Staff),
        ("satis@katalog.local", "Örnek Satış Temsilcisi", UserRole.SalesRep),
        ("bayi@katalog.local", "Örnek Bayi", UserRole.Dealer),
    ];

    public static decimal DealerPrice(decimal basePrice) =>
        Math.Round(basePrice * (1 - DealerDiscount), 2, MidpointRounding.AwayFromZero);
}
