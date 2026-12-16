using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace KatalogSiparis.Infrastructure.Persistence.Configurations;

internal sealed class CustomerConfiguration : IEntityTypeConfiguration<Customer>
{
    public void Configure(EntityTypeBuilder<Customer> builder)
    {
        builder.Property(c => c.Code).HasMaxLength(20);
        builder.HasIndex(c => c.Code).IsUnique();
        builder.Property(c => c.TaxNumber).HasMaxLength(11);
        builder.Property(c => c.TaxOffice).HasMaxLength(100);
        builder.Property(c => c.Phone).HasMaxLength(20);
        builder.Property(c => c.Email).HasMaxLength(256);
        builder.Property(c => c.Address).HasMaxLength(500);
        builder.Property(c => c.City).HasMaxLength(50);
        builder.HasOne(c => c.PriceList).WithMany().HasForeignKey(c => c.PriceListId);
        builder.HasOne(c => c.SalesRep).WithMany().HasForeignKey(c => c.SalesRepUserId);
    }
}
