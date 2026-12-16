using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace KatalogSiparis.Infrastructure.Persistence.Configurations;

internal sealed class ProductConfiguration : IEntityTypeConfiguration<Product>
{
    public void Configure(EntityTypeBuilder<Product> builder)
    {
        builder.Property(p => p.Barcode).HasMaxLength(32);
        builder.HasIndex(p => p.Barcode).IsUnique();
        // Türkçe alfabe sırası (D-034). Arama ayrıca Latin1_General_100_CI_AI ile yapılır (SqlServerProductSearch).
        builder.Property(p => p.Name).UseCollation(SqlServerProductSearch.SortCollation);
        builder.HasIndex(p => p.Name);
        builder.Property(p => p.Unit).HasMaxLength(20);
        builder.Property(p => p.VatRate).HasPrecision(5, 2);
        builder.Property(p => p.ImageFileName).HasMaxLength(100);
        builder.HasOne(p => p.Brand).WithMany(b => b.Products).HasForeignKey(p => p.BrandId);
        builder.HasOne(p => p.Category).WithMany(c => c.Products).HasForeignKey(p => p.CategoryId);
        builder.ToTable(t =>
        {
            t.HasCheckConstraint("CK_Products_BasePrice", "[BasePrice] >= 0");
            t.HasCheckConstraint("CK_Products_VatRate", "[VatRate] >= 0 AND [VatRate] <= 100");
            t.HasCheckConstraint("CK_Products_PackSize", "[PackSize] >= 1");
        });
    }
}
