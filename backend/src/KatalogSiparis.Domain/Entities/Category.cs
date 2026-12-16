using KatalogSiparis.Domain.Common;

namespace KatalogSiparis.Domain.Entities;

public class Category : BaseEntity, IHasRowVersion
{
    public required string Name { get; set; }

    /// <summary>Alt kategori ise üst kategorinin Id'si.</summary>
    public int? ParentId { get; set; }
    public Category? Parent { get; set; }

    public int SortOrder { get; set; }
    public byte[] RowVersion { get; set; } = [];

    public ICollection<Category> Children { get; } = [];
    public ICollection<Product> Products { get; } = [];
}
