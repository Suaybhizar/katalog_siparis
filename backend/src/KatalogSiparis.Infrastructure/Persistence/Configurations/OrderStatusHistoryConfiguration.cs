using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace KatalogSiparis.Infrastructure.Persistence.Configurations;

internal sealed class OrderStatusHistoryConfiguration : IEntityTypeConfiguration<OrderStatusHistory>
{
    public void Configure(EntityTypeBuilder<OrderStatusHistory> builder)
    {
        builder.ToTable("OrderStatusHistory");
        builder.HasQueryFilter(h => !h.Order!.IsDeleted);
        builder.Property(h => h.Note).HasMaxLength(500);
        builder.HasIndex(h => new { h.OrderId, h.ChangedAt });
        builder.HasOne(h => h.Order).WithMany(o => o.StatusHistory).HasForeignKey(h => h.OrderId);
        builder.HasOne(h => h.ChangedByUser).WithMany().HasForeignKey(h => h.ChangedByUserId);
        builder.HasOne(h => h.AuthorizedByUser).WithMany().HasForeignKey(h => h.AuthorizedByUserId);
        builder.ToTable(t =>
        {
            t.HasCheckConstraint("CK_OrderStatusHistory_ToStatus", $"[ToStatus] IN ({OrderStatusSql.Values})");
            t.HasCheckConstraint(
                "CK_OrderStatusHistory_FromStatus",
                $"[FromStatus] IS NULL OR ([FromStatus] IN ({OrderStatusSql.Values}) AND [FromStatus] <> [ToStatus])");
        });
    }
}
