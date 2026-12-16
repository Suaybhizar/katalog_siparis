using KatalogSiparis.Domain.Common;

namespace KatalogSiparis.Domain.Entities;

/// <summary>Barkod, ad, fiyat ve KDV sipariş anında kopyalanır.</summary>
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
    public decimal LineTotalExVat { get; set; }
    public decimal LineVat { get; set; }
}
