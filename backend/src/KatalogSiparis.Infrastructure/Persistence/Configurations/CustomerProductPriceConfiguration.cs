using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace KatalogSiparis.Infrastructure.Persistence.Configurations;

internal sealed class CustomerProductPriceConfiguration : IEntityTypeConfiguration<CustomerProductPrice>
{
    public void Configure(EntityTypeBuilder<CustomerProductPrice> builder)
    {
        builder.HasIndex(p => new { p.CustomerId, p.ProductId }).IsUnique();
        // Silinen müşterinin veya ürünün özel fiyatı da görünmez.
        builder.HasQueryFilter(p => !p.Customer!.IsDeleted && !p.Product!.IsDeleted);
        builder.HasOne(p => p.Customer).WithMany(c => c.ProductPrices).HasForeignKey(p => p.CustomerId);
        builder.HasOne(p => p.Product).WithMany().HasForeignKey(p => p.ProductId);
        builder.ToTable(t => t.HasCheckConstraint("CK_CustomerProductPrices_Price", "[Price] >= 0"));
    }
}
