using KatalogSiparis.Domain.Common;

namespace KatalogSiparis.Domain.Entities;

/// <summary>Barkod, ad, fiyat ve KDV sipariş anında kopyalanır. Tutarlar <see cref="Pricing.LineAmounts"/> ile hesaplanır.</summary>
public class OrderItem : BaseEntity
{
    public int OrderId { get; set; }
    public Order? Order { get; set; }

    public int ProductId { get; set; }
    public Product? Product { get; set; }

    public required string Barcode { get; set; }
    public required string ProductName { get; set; }
    public int Quantity { get; set; }
    public decimal UnitPriceExVat { get; set; }
    public decimal VatRate { get; set; }

    /// <summary>Satır iskontosu, yüzde (0–100). D-035.</summary>
    public decimal DiscountRate { get; set; }

    /// <summary>İskonto tutarı (KDV hariç).</summary>
    public decimal LineDiscount { get; set; }

    /// <summary>İskonto düşülmüş, KDV hariç satır tutarı.</summary>
    public decimal LineTotalExVat { get; set; }
    public decimal LineVat { get; set; }
}
