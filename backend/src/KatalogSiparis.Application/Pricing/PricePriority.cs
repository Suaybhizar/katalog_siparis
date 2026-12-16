namespace KatalogSiparis.Application.Pricing;

/// <summary>KDV hariç birim fiyat ve kaynağı.</summary>
public readonly record struct ResolvedPrice(decimal Price, PriceSource Source);

/// <summary>
/// Fiyat önceliği kuralı (CLAUDE.md §4): müşteriye özel → müşterinin listesi → varsayılan liste → temel fiyat.
/// Sıralamada kullanılan SQL ifadesi (<see cref="PricedProduct.EffectivePrice"/>) aynı sırayı izler.
/// </summary>
public static class PricePriority
{
    public static ResolvedPrice Pick(decimal? special, decimal? customerList, decimal? defaultList, decimal basePrice) =>
        special is { } s ? new(s, PriceSource.Special)
        : customerList is { } c ? new(c, PriceSource.CustomerList)
        : defaultList is { } d ? new(d, PriceSource.DefaultList)
        : new(basePrice, PriceSource.Base);

    /// <summary>Liste <paramref name="nowUtc"/> anında geçerli mi? Başlangıç dahil, bitiş hariç; boş sınır yok sayılır.</summary>
    public static bool IsActive(DateTime? validFrom, DateTime? validTo, DateTime nowUtc) =>
        (validFrom is null || validFrom <= nowUtc) && (validTo is null || nowUtc < validTo);
}
