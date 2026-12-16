using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace KatalogSiparis.Infrastructure.Persistence.Configurations;

internal sealed class UserConfiguration : IEntityTypeConfiguration<User>
{
    public void Configure(EntityTypeBuilder<User> builder)
    {
        builder.Property(u => u.Email).HasMaxLength(256);
        builder.HasIndex(u => u.Email).IsUnique();
        builder.Property(u => u.PasswordHash).HasMaxLength(500);
        // Genel kural (AppDbContext: string en fazla 200) zaten 200 veriyor; doğrulayıcıyla (UserRules) aynı sınır açıkça burada.
        builder.Property(u => u.FullName).HasMaxLength(200);
        builder.HasOne(u => u.Customer).WithMany().HasForeignKey(u => u.CustomerId);
    }
}
