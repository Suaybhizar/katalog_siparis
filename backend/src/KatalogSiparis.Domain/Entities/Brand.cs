using KatalogSiparis.Domain.Common;

namespace KatalogSiparis.Domain.Entities;

public class Brand : BaseEntity, IHasRowVersion
{
    public required string Name { get; set; }
    public byte[] RowVersion { get; set; } = [];

    public ICollection<Product> Products { get; } = [];
}
