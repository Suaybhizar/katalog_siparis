using KatalogSiparis.Domain.Common;

namespace KatalogSiparis.Domain.Entities;

public class PriceList : BaseEntity, IHasRowVersion
{
    public required string Name { get; set; }
    public bool IsDefault { get; set; }

    /// <summary>UTC. Boşsa başlangıç sınırı yok.</summary>
    public DateTime? ValidFrom { get; set; }

    /// <summary>UTC. Boşsa bitiş sınırı yok.</summary>
    public DateTime? ValidTo { get; set; }

    public byte[] RowVersion { get; set; } = [];

    public ICollection<PriceListItem> Items { get; } = [];
}
