namespace KatalogSiparis.Application.Pricing;

/// <summary>Çözülen fiyatın nereden geldiği. Öncelik yukarıdan aşağıya.</summary>
public enum PriceSource
{
    /// <summary>Müşteriye özel ürün fiyatı.</summary>
    Special = 1,

    /// <summary>Müşterinin fiyat listesi.</summary>
    CustomerList = 2,

    /// <summary>Varsayılan (genel) fiyat listesi.</summary>
    DefaultList = 3,

    /// <summary>Üründeki temel fiyat; hiçbir listede yoksa.</summary>
    Base = 4,
}
