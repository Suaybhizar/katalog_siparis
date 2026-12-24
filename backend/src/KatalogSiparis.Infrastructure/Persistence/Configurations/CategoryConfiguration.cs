using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace KatalogSiparis.Infrastructure.Persistence.Configurations;

internal sealed class CategoryConfiguration : IEntityTypeConfiguration<Category>
{
    public void Configure(EntityTypeBuilder<Category> builder)
    {
        builder.Property(c => c.Name).HasMaxLength(100);
        builder.HasOne(c => c.Parent).WithMany(c => c.Children).HasForeignKey(c => c.ParentId);
        builder.HasIndex(c => new { c.ParentId, c.Name }).IsUnique();
        // Yukarıdaki indeks EF filtresi yüzünden üst kategorileri (ParentId NULL) kapsamaz.
        builder.HasIndex(c => c.Name).IsUnique().HasFilter("[ParentId] IS NULL");
    }
}
