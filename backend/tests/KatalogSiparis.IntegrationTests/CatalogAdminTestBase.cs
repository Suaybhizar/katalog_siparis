using System.Globalization;
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Products;
using KatalogSiparis.Domain.Common;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.ChangeTracking;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>
/// Marka/kategori yazma testleri. Veritabanı ortak (seed sayıları sabit): her testin eklediği adlar <see cref="Tag"/>
/// içerir ve test sonunda (hata olsa da) gerçekten silinir.
/// </summary>
public abstract class CatalogAdminTestBase(ApiFactory factory) : IAsyncLifetime
{
    protected const string StaleVersion = "AAAAAAAAAAA=";

    protected ApiFactory Factory { get; } = factory;

    protected string Tag { get; } = "ZZ" + Guid.NewGuid().ToString("N")[..10].ToUpperInvariant();

    public Task InitializeAsync() => Task.CompletedTask;

    public async Task DisposeAsync()
    {
        var tag = Tag;
        await using var scope = Factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        await db.Products.IgnoreQueryFilters().Where(p => p.Name.Contains(tag)).ExecuteDeleteAsync();
        // Önce yapraklar: üst kategori alt kategorisi varken silinemez.
        while (await db.Categories.Where(c => c.Name.Contains(tag) && !c.Children.Any()).ExecuteDeleteAsync() > 0)
        {
        }
        await db.Brands.Where(b => b.Name.Contains(tag)).ExecuteDeleteAsync();
    }

    protected Task<HttpClient> AdminAsync() => Factory.CreateClientAsAsync(UserRole.Admin);

    protected async Task<T> DbAsync<T>(Func<AppDbContext, Task<T>> query)
    {
        await using var scope = Factory.Services.CreateAsyncScope();
        return await query(scope.ServiceProvider.GetRequiredService<AppDbContext>());
    }

    protected static async Task<JsonElement> ReadAsync(HttpResponseMessage response, HttpStatusCode expected)
    {
        response.StatusCode.Should().Be(expected, await response.Content.ReadAsStringAsync());
        return await response.Content.ReadFromJsonAsync<JsonElement>();
    }

    protected static async Task ShouldBeInvalidAsync(HttpResponseMessage response, string field)
    {
        var problem = await ReadAsync(response, HttpStatusCode.BadRequest);
        problem.GetProperty("errors").TryGetProperty(field, out _).Should().BeTrue($"{field} alanında hata olmalı");
    }

    protected static async Task ShouldConflictAsync(HttpResponseMessage response, string message)
    {
        var problem = await ReadAsync(response, HttpStatusCode.Conflict);
        problem.GetProperty("title").GetString().Should().Be(message);
    }

    protected Task<AuditLog> AuditAsync(string action, string entity, int entityId)
    {
        var id = entityId.ToString(CultureInfo.InvariantCulture);
        return DbAsync(db => db.AuditLogs.SingleAsync(
            a => a.Action == action && a.Entity == entity && a.EntityId == id && a.UserId != null));
    }

    /// <summary>Etiketli adla ürün ekler; <paramref name="deleted"/> ise soft delete edilir.</summary>
    protected async Task AddProductAsync(int? brandId = null, int? categoryId = null, bool deleted = false)
    {
        using var admin = await AdminAsync();
        var (seedBrand, seedCategory) = await DbAsync(async db => (
            await db.Brands.OrderBy(b => b.Id).Select(b => b.Id).FirstAsync(),
            await db.Categories.OrderBy(c => c.Id).Select(c => c.Id).FirstAsync()));
        var barcode = Ean13.WithCheckDigit(
            "2" + Random.Shared.NextInt64(10_000_000_000, 99_999_999_999).ToString(CultureInfo.InvariantCulture));
        var input = new ProductInput(
            barcode, $"Ürün {Tag}", brandId ?? seedBrand, categoryId ?? seedCategory, "Adet", 1, 20m, 12.5m);

        var product = await ReadAsync(await admin.PostAsJsonAsync("/api/v1/admin/products", input), HttpStatusCode.Created);
        if (deleted)
        {
            var id = product.GetProperty("id").GetInt32();
            (await admin.DeleteAsync($"/api/v1/admin/products/{id}")).StatusCode.Should().Be(HttpStatusCode.NoContent);
        }
    }

    /// <summary>İlk kaydetmeden önce <paramref name="beforeSave"/>'i çalıştırır: kontrol ile silme arasındaki yarış.</summary>
    protected sealed class RacingDbContext(AppDbContext inner, Func<Task> beforeSave) : IAppDbContext
    {
        private Func<Task>? pending = beforeSave;

        public DbSet<User> Users => inner.Users;
        public DbSet<RefreshToken> RefreshTokens => inner.RefreshTokens;
        public DbSet<Brand> Brands => inner.Brands;
        public DbSet<Category> Categories => inner.Categories;
        public DbSet<Product> Products => inner.Products;
        public DbSet<PriceList> PriceLists => inner.PriceLists;
        public DbSet<PriceListItem> PriceListItems => inner.PriceListItems;
        public DbSet<Customer> Customers => inner.Customers;
        public DbSet<CustomerProductPrice> CustomerProductPrices => inner.CustomerProductPrices;
        public DbSet<Order> Orders => inner.Orders;
        public DbSet<OrderItem> OrderItems => inner.OrderItems;
        public DbSet<OrderStatusHistory> OrderStatusHistory => inner.OrderStatusHistory;
        public DbSet<ImportJob> ImportJobs => inner.ImportJobs;
        public DbSet<AuditLog> AuditLogs => inner.AuditLogs;

        public EntityEntry<TEntity> Entry<TEntity>(TEntity entity) where TEntity : class => inner.Entry(entity);

        public void ClearTracking() => inner.ClearTracking();

        public async Task<int> SaveChangesAsync(CancellationToken cancellationToken = default)
        {
            if (pending is { } action)
            {
                pending = null;
                await action();
            }
            return await inner.SaveChangesAsync(cancellationToken);
        }

        public Task ExecuteInTransactionAsync(Func<Task> action, CancellationToken cancellationToken = default) =>
            inner.ExecuteInTransactionAsync(action, cancellationToken);
    }
}
