using KatalogSiparis.Domain.Common;

namespace KatalogSiparis.Domain.Entities;

/// <summary>Müşteriye özel fiyat; fiyat önceliğinde en üstte.</summary>
public class CustomerProductPrice : BaseEntity
{
    public int CustomerId { get; set; }
    public Customer? Customer { get; set; }

    public int ProductId { get; set; }
    public Product? Product { get; set; }

    /// <summary>KDV hariç.</summary>
    public decimal Price { get; set; }
}
