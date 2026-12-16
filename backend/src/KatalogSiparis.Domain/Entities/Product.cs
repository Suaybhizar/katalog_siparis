using KatalogSiparis.Domain.Common;

namespace KatalogSiparis.Domain.Entities;

public class Product : BaseEntity, ISoftDeletable, IHasRowVersion
{
    /// <summary>Ürün anahtarı. Görsel dosya adı da barkoddur.</summary>
    public required string Barcode { get; set; }
    public required string Name { get; set; }

    public int BrandId { get; set; }
    public Brand? Brand { get; set; }

    public int CategoryId { get; set; }
    public Category? Category { get; set; }

    /// <summary>Satış birimi, ör. "Adet".</summary>
    public required string Unit { get; set; }

    /// <summary>Koli içi adet.</summary>
    public int PackSize { get; set; } = 1;

    /// <summary>Yüzde, ör. 20.</summary>
    public decimal VatRate { get; set; }

    /// <summary>KDV hariç genel fiyat.</summary>
    public decimal BasePrice { get; set; }

    public bool IsActive { get; set; } = true;
    public string? ImageFileName { get; set; }

    public bool IsDeleted { get; set; }
    public DateTime? DeletedAt { get; set; }
    public byte[] RowVersion { get; set; } = [];
}
