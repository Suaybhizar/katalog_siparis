using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.UnitTests.Persistence;

/// <summary>EF modelinin sütun sınırları. Veritabanına bağlanmaz.</summary>
public sealed class ModelConfigurationTests
{
    [Fact]
    public void User_full_name_is_limited_to_200_characters_like_the_validator()
    {
        using var db = new AppDbContext(
            new DbContextOptionsBuilder<AppDbContext>().UseSqlServer("Server=unused").Options);

        var property = db.Model.FindEntityType(typeof(User))!.FindProperty(nameof(User.FullName))!;

        property.GetMaxLength().Should().Be(200);
        property.IsNullable.Should().BeFalse();
    }
}
