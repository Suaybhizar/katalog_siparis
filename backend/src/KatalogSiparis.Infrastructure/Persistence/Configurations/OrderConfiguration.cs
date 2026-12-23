using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace KatalogSiparis.Infrastructure.Persistence.Configurations;

internal sealed class OrderConfiguration : IEntityTypeConfiguration<Order>
{
    public void Configure(EntityTypeBuilder<Order> builder)
    {
        builder.Property(o => o.OrderNumber).HasMaxLength(20);
        builder.HasIndex(o => o.OrderNumber).IsUnique();
        builder.Property(o => o.Note).HasMaxLength(1000);
        builder.Property(o => o.IdempotencyKey).HasMaxLength(64);
        builder.HasIndex(o => o.IdempotencyKey).IsUnique().HasFilter("[IdempotencyKey] IS NOT NULL");
        builder.HasIndex(o => new { o.CustomerId, o.Status });
        builder.HasIndex(o => o.CreatedAt);
        builder.HasOne(o => o.Customer).WithMany().HasForeignKey(o => o.CustomerId);
        builder.HasOne(o => o.CreatedByUser).WithMany().HasForeignKey(o => o.CreatedByUserId);
        // Durum metin olarak saklanır (D-020); veritabanı da yalnızca bilinen değerleri kabul eder.
        builder.ToTable(t => t.HasCheckConstraint("CK_Orders_Status", $"[Status] IN ({OrderStatusSql.Values})"));
    }
}
