using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace KatalogSiparis.Infrastructure.Persistence.Configurations;

internal sealed class AuditLogConfiguration : IEntityTypeConfiguration<AuditLog>
{
    public void Configure(EntityTypeBuilder<AuditLog> builder)
    {
        builder.Property(a => a.Action).HasMaxLength(50);
        builder.Property(a => a.Entity).HasMaxLength(100);
        builder.Property(a => a.EntityId).HasMaxLength(50);
        builder.Property(a => a.OldValues).HasMaxLength(-1);
        builder.Property(a => a.NewValues).HasMaxLength(-1);
        builder.Property(a => a.Ip).HasMaxLength(45);
        builder.HasIndex(a => new { a.Entity, a.EntityId });
        builder.HasIndex(a => a.CreatedAt);
    }
}
