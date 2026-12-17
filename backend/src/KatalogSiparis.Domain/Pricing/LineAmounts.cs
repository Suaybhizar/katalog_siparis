namespace KatalogSiparis.Domain.Pricing;

/// <summary>
/// Sipariş satırı tutarları (KDV hariç birim fiyat üzerinden).
/// Sıra: brüt → satır iskontosu (D-035) → net → KDV. Her adım 2 haneye, yarım kuruş yukarı yuvarlanır (D-004).
/// </summary>
public sealed record LineAmounts(decimal GrossExVat, decimal Discount, decimal NetExVat, decimal Vat)
{
    public decimal Total => NetExVat + Vat;

    /// <param name="unitPriceExVat">KDV hariç birim fiyat, 0 veya üstü.</param>
    /// <param name="quantity">Adet, 1 veya üstü.</param>
    /// <param name="vatRate">KDV oranı, yüzde (ör. 20), 0–100.</param>
    /// <param name="discountRate">Satır iskontosu, yüzde, 0–100.</param>
    public static LineAmounts Calculate(decimal unitPriceExVat, int quantity, decimal vatRate, decimal discountRate)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(unitPriceExVat);
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(quantity);
        EnsurePercent(vatRate, nameof(vatRate));
        EnsurePercent(discountRate, nameof(discountRate));

        var gross = Round(unitPriceExVat * quantity);
        var discount = Round(gross * discountRate / 100m);
        var net = gross - discount;
        var vat = Round(net * vatRate / 100m);

        return new LineAmounts(gross, discount, net, vat);
    }

    private static decimal Round(decimal value) => Math.Round(value, 2, MidpointRounding.AwayFromZero);

    private static void EnsurePercent(decimal value, string paramName)
    {
        if (value is < 0m or > 100m)
        {
            throw new ArgumentOutOfRangeException(paramName, value, "Oran 0 ile 100 arasında olmalıdır.");
        }
    }
}
