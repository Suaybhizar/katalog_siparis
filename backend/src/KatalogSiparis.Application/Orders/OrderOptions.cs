namespace KatalogSiparis.Application.Orders;

/// <summary>Sipariş ayarları (appsettings "Orders").</summary>
public sealed class OrderOptions
{
    public const string SectionName = "Orders";

    /// <summary>Satış Temsilcisinin bir satıra verebileceği en yüksek iskonto, yüzde. Varsayılan 0 (D-040).</summary>
    public decimal SalesRepMaxDiscountRate { get; set; }

    public bool IsValid => SalesRepMaxDiscountRate is >= 0m and <= 100m;
}
