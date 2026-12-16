using KatalogSiparis.Domain.Common;

namespace KatalogSiparis.Domain.Entities;

public class PriceListItem : BaseEntity
{
    public int PriceListId { get; set; }
    public PriceList? PriceList { get; set; }

    public int ProductId { get; set; }
    public Product? Product { get; set; }

    /// <summary>KDV hariç.</summary>
    public decimal Price { get; set; }
}
