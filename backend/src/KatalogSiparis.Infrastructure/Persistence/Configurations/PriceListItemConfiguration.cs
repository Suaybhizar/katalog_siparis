using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace KatalogSiparis.Infrastructure.Persistence.Configurations;

internal sealed class PriceListItemConfiguration : IEntityTypeConfiguration<PriceListItem>
{
    public void Configure(EntityTypeBuilder<PriceListItem> builder)
    {
        builder.HasIndex(i => new { i.PriceListId, i.ProductId }).IsUnique();
        // Silinen ürünün liste fiyatı da görünmez.
        builder.HasQueryFilter(i => !i.Product!.IsDeleted);
        builder.HasOne(i => i.PriceList).WithMany(p => p.Items).HasForeignKey(i => i.PriceListId);
        builder.HasOne(i => i.Product).WithMany().HasForeignKey(i => i.ProductId);
        builder.ToTable(t => t.HasCheckConstraint("CK_PriceListItems_Price", "[Price] >= 0"));
    }
}
