using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Infrastructure.Persistence;
using KatalogSiparis.Infrastructure.Persistence.Interceptors;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Time.Testing;

namespace KatalogSiparis.UnitTests.Persistence;

/// <summary>Veritabanına bağlanmadan: yalnızca ChangeTracker üzerinde çalışır.</summary>
public sealed class AuditableEntityInterceptorTests : IDisposable
{
    private static readonly DateTimeOffset Now = new(2026, 12, 16, 9, 30, 0, TimeSpan.FromHours(3));

    private readonly FakeTimeProvider _time = new(Now);
    private readonly AppDbContext _db = new(
        new DbContextOptionsBuilder<AppDbContext>().UseSqlServer("Server=unused").Options);
    private readonly AuditableEntityInterceptor _interceptor;

    public AuditableEntityInterceptorTests() =>
        _interceptor = new AuditableEntityInterceptor(new TestUser(), _time);

    [Fact]
    public void Added_entity_gets_utc_created_fields()
    {
        var brand = new Brand { Name = "Yeni" };
        _db.Brands.Add(brand);

        _interceptor.Apply(_db);

        brand.CreatedAt.Should().Be(Now.UtcDateTime);
        brand.CreatedAt.Kind.Should().Be(DateTimeKind.Utc);
        brand.CreatedBy.Should().Be("test-user");
        brand.UpdatedAt.Should().BeNull();
    }

    [Fact]
    public void Modified_entity_gets_updated_fields_and_keeps_created_fields()
    {
        var created = new DateTime(2026, 1, 1, 0, 0, 0, DateTimeKind.Utc);
        var brand = new Brand { Id = 1, Name = "Eski", CreatedAt = created, CreatedBy = "ilk" };
        _db.Brands.Attach(brand);
        brand.Name = "Değişti";
        _db.ChangeTracker.DetectChanges();

        _interceptor.Apply(_db);

        brand.UpdatedAt.Should().Be(Now.UtcDateTime);
        brand.UpdatedBy.Should().Be("test-user");
        _db.Entry(brand).Property(b => b.CreatedAt).IsModified.Should().BeFalse();
        _db.Entry(brand).Property(b => b.CreatedBy).IsModified.Should().BeFalse();
    }

    [Fact]
    public void Deleting_soft_deletable_entity_marks_it_instead_of_removing()
    {
        var product = NewProduct();
        _db.Products.Attach(product);
        _db.Products.Remove(product);

        _interceptor.Apply(_db);

        _db.Entry(product).State.Should().Be(EntityState.Modified);
        product.IsDeleted.Should().BeTrue();
        product.DeletedAt.Should().Be(Now.UtcDateTime);
    }

    [Fact]
    public void Deleting_non_soft_deletable_entity_stays_deleted()
    {
        var item = new PriceListItem { Id = 1, PriceListId = 1, ProductId = 1, Price = 10m };
        _db.PriceListItems.Attach(item);
        _db.PriceListItems.Remove(item);

        _interceptor.Apply(_db);

        _db.Entry(item).State.Should().Be(EntityState.Deleted);
    }

    public void Dispose() => _db.Dispose();

    private static Product NewProduct() => new()
    {
        Id = 1, Barcode = "8690000000011", Name = "Krem", Unit = "Adet", BrandId = 1, CategoryId = 1,
    };

    private sealed class TestUser : ICurrentUser
    {
        public int? UserId => 1;
        public KatalogSiparis.Domain.Enums.UserRole? Role => null;
        public int? CustomerId => null;
        public string Name => "test-user";
        public string? IpAddress => null;
    }
}
