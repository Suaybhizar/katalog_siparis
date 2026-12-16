using KatalogSiparis.Domain.Common;

namespace KatalogSiparis.Domain.Entities;

public class Customer : BaseEntity, ISoftDeletable, IHasRowVersion
{
    public required string Code { get; set; }
    public required string Title { get; set; }
    public string? TaxNumber { get; set; }
    public string? TaxOffice { get; set; }
    public string? Phone { get; set; }
    public string? Email { get; set; }
    public string? Address { get; set; }
    public string? City { get; set; }

    public int? PriceListId { get; set; }
    public PriceList? PriceList { get; set; }

    public int? SalesRepUserId { get; set; }
    public User? SalesRep { get; set; }

    public bool IsActive { get; set; } = true;

    public bool IsDeleted { get; set; }
    public DateTime? DeletedAt { get; set; }
    public byte[] RowVersion { get; set; } = [];

    public ICollection<CustomerProductPrice> ProductPrices { get; } = [];
}
