using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

[Collection(ApiTestGroup.Name)]
public sealed class DatabaseTests(ApiFactory factory) : IDisposable
{
    private readonly IServiceScope _scope = factory.Services.CreateScope();
    private AppDbContext Db => _scope.ServiceProvider.GetRequiredService<AppDbContext>();

    [Fact]
    public async Task Database_is_created_with_all_migrations_applied()
    {
        (await Db.Database.GetPendingMigrationsAsync()).Should().BeEmpty();
        (await Db.Database.GetAppliedMigrationsAsync()).Should().NotBeEmpty();
    }

    [Fact]
    public async Task Seed_data_is_loaded()
    {
        (await Db.Brands.CountAsync()).Should().Be(3);
        (await Db.Categories.CountAsync()).Should().Be(5);
        (await Db.Products.CountAsync(p => p.Barcode.StartsWith("8690000000"))).Should().Be(30);
        (await Db.PriceLists.CountAsync()).Should().Be(2);
        (await Db.PriceLists.CountAsync(p => p.IsDefault)).Should().Be(1);
        // Diğer testler ortak veritabanına kayıt ekleyebilir; yalnızca seed kodları sayılır.
        string[] seedCodes = ["C001", "C002", "C003", "C004", "C005"];
        (await Db.Customers.CountAsync(c => seedCodes.Contains(c.Code))).Should().Be(5);
        (await Db.CustomerProductPrices.CountAsync()).Should().BeGreaterThan(0);
    }

    [Fact]
    public async Task Seed_creates_one_user_per_role_with_hashed_password()
    {
        // Diğer testler ortak veritabanına kullanıcı ekleyebilir; yalnızca seed e-postaları sayılır.
        var seedEmails = Infrastructure.Persistence.Seed.SeedData.Users.Select(u => u.Email).ToList();
        var users = await Db.Users.Where(u => seedEmails.Contains(u.Email)).ToListAsync();

        users.Select(u => u.Role).Should().BeEquivalentTo(
            [UserRole.Admin, UserRole.Staff, UserRole.SalesRep, UserRole.Dealer]);
        users.Single(u => u.Role == UserRole.Dealer).CustomerId.Should().NotBeNull();

        var admin = users.Single(u => u.Role == UserRole.Admin);
        admin.PasswordHash.Should().NotContain(factory.AdminPassword);
        _scope.ServiceProvider.GetRequiredService<IPasswordHasher>()
            .Verify(admin.PasswordHash, factory.AdminPassword).Should().Be(PasswordVerification.Success);
    }

    [Fact]
    public async Task Duplicate_barcode_is_rejected_by_unique_index()
    {
        var existing = await Db.Products.AsNoTracking().FirstAsync();
        Db.Products.Add(NewProduct(existing.Barcode, existing.BrandId, existing.CategoryId));

        var act = () => Db.SaveChangesAsync();

        // Sağlayıcı hatası uygulamanın türüne çevrilir; API bunu 409'a eşler (D-024).
        await act.Should().ThrowAsync<UniqueConstraintException>();
    }

    [Fact]
    public async Task Deleted_product_is_soft_deleted_and_hidden_from_queries()
    {
        var template = await Db.Products.AsNoTracking().FirstAsync();
        var product = NewProduct("2990000000017", template.BrandId, template.CategoryId);
        Db.Products.Add(product);
        await Db.SaveChangesAsync();

        product.CreatedAt.Should().BeCloseTo(DateTime.UtcNow, TimeSpan.FromMinutes(1));
        product.CreatedBy.Should().Be("system");

        Db.Products.Remove(product);
        await Db.SaveChangesAsync();
        Db.ChangeTracker.Clear();

        (await Db.Products.AnyAsync(p => p.Id == product.Id)).Should().BeFalse();
        var stored = await Db.Products.IgnoreQueryFilters().SingleAsync(p => p.Id == product.Id);
        stored.IsDeleted.Should().BeTrue();
        stored.DeletedAt.Should().NotBeNull();
    }

    public void Dispose() => _scope.Dispose();

    private static Product NewProduct(string barcode, int brandId, int categoryId) => new()
    {
        Barcode = barcode,
        Name = "Test Ürünü",
        Unit = "Adet",
        BrandId = brandId,
        CategoryId = categoryId,
        VatRate = 20m,
        BasePrice = 10m,
    };
}
