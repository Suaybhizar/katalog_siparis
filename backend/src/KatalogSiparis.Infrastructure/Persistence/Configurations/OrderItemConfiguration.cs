using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace KatalogSiparis.Infrastructure.Persistence.Configurations;

internal sealed class OrderItemConfiguration : IEntityTypeConfiguration<OrderItem>
{
    public void Configure(EntityTypeBuilder<OrderItem> builder)
    {
        builder.Property(i => i.Barcode).HasMaxLength(32);
        builder.Property(i => i.VatRate).HasPrecision(5, 2);
        builder.Property(i => i.DiscountRate).HasPrecision(5, 2);
        // Silinen siparişin satırları da görünmez. Ürün silinse de satır kalır (bilgiler kopyalandı).
        builder.HasQueryFilter(i => !i.Order!.IsDeleted);
        builder.HasOne(i => i.Order).WithMany(o => o.Items).HasForeignKey(i => i.OrderId);
        builder.HasOne(i => i.Product).WithMany().HasForeignKey(i => i.ProductId);
        builder.ToTable(t =>
        {
            t.HasCheckConstraint("CK_OrderItems_Quantity", "[Quantity] > 0");
            t.HasCheckConstraint("CK_OrderItems_DiscountRate", "[DiscountRate] >= 0 AND [DiscountRate] <= 100");
            t.HasCheckConstraint("CK_OrderItems_LineDiscount", "[LineDiscount] >= 0");
        });
    }
}
