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

    /// <summary>UTC. Doluysa kişisel veri kalıcı olarak kaldırılmıştır (KVKK); kayıt geri getirilemez.</summary>
    public DateTime? AnonymizedAt { get; private set; }

    public byte[] RowVersion { get; set; } = [];

    public ICollection<CustomerProductPrice> ProductPrices { get; } = [];

    /// <summary>
    /// Kişisel alanları kaldırır. Kod da değişir: aynı kodla açılan yeni müşteri bu kaydın siparişlerine bağlanmaz.
    /// </summary>
    public void Anonymize(string code, string title, DateTime utcNow)
    {
        if (!IsDeleted || AnonymizedAt is not null)
        {
            throw new InvalidOperationException("Yalnızca silinmiş ve anonimleştirilmemiş müşteri anonimleştirilebilir.");
        }

        Code = code;
        Title = title;
        TaxNumber = TaxOffice = Phone = Email = Address = City = null;
        SalesRepUserId = null;
        AnonymizedAt = utcNow;
    }
}
