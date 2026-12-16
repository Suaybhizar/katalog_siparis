using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Pricing;
using KatalogSiparis.Infrastructure.Persistence;
using KatalogSiparis.Infrastructure.Persistence.Seed;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>Fiyat çözümü gerçek SQL Server'da, seed verisiyle. Liste değiştiren testler işlemi geri alır.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class PriceResolverTests(ApiFactory factory)
{
    [Theory]
    [InlineData("C001", 1, 75.00, PriceSource.Special)]
    [InlineData("C001", 4, 45.00, PriceSource.Special)]
    [InlineData("C001", 2, null, PriceSource.CustomerList)] // Bayi Listesi, ilk 15 ürün
    [InlineData("C001", 20, null, PriceSource.DefaultList)] // Bayi Listesi'nde yok → Genel Liste
    [InlineData("C002", 1, null, PriceSource.CustomerList)] // C001'in özel fiyatı C002'ye sızmaz
    [InlineData("C003", 3, 139.00, PriceSource.Special)]
    [InlineData("C003", 2, null, PriceSource.DefaultList)] // listesi yok → Genel Liste
    public async Task Resolves_seed_prices_by_priority(string customerCode, int productNo, double? expectedSpecial, PriceSource expectedSource)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var resolver = scope.ServiceProvider.GetRequiredService<PriceResolver>();
        var seed = SeedData.Products.Single(p => p.No == productNo);
        var customerId = await db.Customers.Where(c => c.Code == customerCode).Select(c => c.Id).SingleAsync();

        var priced = await PriceOfAsync(db, resolver, await resolver.GetScopeAsync(customerId, default), seed.Barcode);

        var expectedPrice = expectedSource switch
        {
            PriceSource.Special => (decimal)expectedSpecial!.Value,
            PriceSource.CustomerList => SeedData.DealerPrice(seed.Price),
            _ => seed.Price,
        };
        priced.Should().Be(new ResolvedPrice(expectedPrice, expectedSource));
    }

    [Fact]
    public async Task Without_customer_default_list_is_used()
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var resolver = scope.ServiceProvider.GetRequiredService<PriceResolver>();
        var seed = SeedData.Products.Single(p => p.No == 1);

        var priced = await PriceOfAsync(db, resolver, await resolver.GetScopeAsync(null, default), seed.Barcode);

        priced.Should().Be(new ResolvedPrice(seed.Price, PriceSource.DefaultList));
    }

    [Fact]
    public async Task Expired_customer_list_falls_back_to_default_list()
    {
        await InRolledBackTransactionAsync(async (db, resolver) =>
        {
            var dealerList = await db.PriceLists.SingleAsync(l => l.Name == SeedData.DealerPriceList);
            dealerList.ValidTo = DateTime.UtcNow.AddDays(-1);
            await db.SaveChangesAsync();
            var customerId = await db.Customers.Where(c => c.Code == "C002").Select(c => c.Id).SingleAsync();
            var seed = SeedData.Products.Single(p => p.No == 2);

            var scopeInfo = await resolver.GetScopeAsync(customerId, default);
            var priced = await PriceOfAsync(db, resolver, scopeInfo, seed.Barcode);

            scopeInfo.CustomerListId.Should().BeNull();
            priced.Should().Be(new ResolvedPrice(seed.Price, PriceSource.DefaultList));
        });
    }

    [Fact]
    public async Task Not_yet_valid_default_list_falls_back_to_base_price()
    {
        await InRolledBackTransactionAsync(async (db, resolver) =>
        {
            var defaultList = await db.PriceLists.SingleAsync(l => l.IsDefault);
            defaultList.ValidFrom = DateTime.UtcNow.AddDays(1);
            var product = await db.Products.SingleAsync(p => p.Barcode == SeedData.Products[0].Barcode);
            product.BasePrice = 1234.56m; // listeden ayırt edilebilsin
            await db.SaveChangesAsync();

            var priced = await PriceOfAsync(db, resolver, await resolver.GetScopeAsync(null, default), product.Barcode);

            priced.Should().Be(new ResolvedPrice(1234.56m, PriceSource.Base));
        });
    }

    [Fact]
    public async Task Unknown_or_deleted_customer_is_not_found()
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var resolver = scope.ServiceProvider.GetRequiredService<PriceResolver>();

        var act = () => resolver.GetScopeAsync(int.MaxValue, default);

        await act.Should().ThrowAsync<NotFoundException>();
    }

    [Fact]
    public async Task A_page_of_priced_products_is_a_single_query()
    {
        var commands = new CommandCounter();
        var options = new DbContextOptionsBuilder<AppDbContext>()
            .UseSqlServer(ApiFactory.ConnectionString)
            .AddInterceptors(commands)
            .Options;
        await using var db = new AppDbContext(options);
        var resolver = new PriceResolver(db, TimeProvider.System);
        var customerId = await db.Customers.Where(c => c.Code == "C001").Select(c => c.Id).SingleAsync();
        var pricingScope = await resolver.GetScopeAsync(customerId, default);
        commands.Count = 0;

        var page = await resolver.Apply(db.Products.AsNoTracking(), pricingScope)
            .OrderBy(PricedProduct.EffectivePrice)
            .Take(30)
            .ToListAsync();

        page.Should().HaveCount(30);
        commands.Count.Should().Be(1, "fiyat adayları ilişkili alt sorgu olmalı, ürün başına ayrı sorgu (N+1) olmamalı");
        page.Select(p => p.Resolve().Price).Should().BeInAscendingOrder("SQL sıralaması PricePriority.Pick ile aynı fiyatı kullanmalı");
    }

    private static async Task<ResolvedPrice> PriceOfAsync(AppDbContext db, PriceResolver resolver, PricingScope scope, string barcode)
    {
        var priced = await resolver.Apply(db.Products.AsNoTracking().Where(p => p.Barcode == barcode), scope).SingleAsync();
        return priced.Resolve();
    }

    private static async Task InRolledBackTransactionAsync(Func<AppDbContext, PriceResolver, Task> body)
    {
        // Yeniden deneme stratejisi kullanıcı işlemine izin vermez; düz bağlam kullanılır.
        await using var db = TestDatabase.Open(ApiFactory.ConnectionString);
        var resolver = new PriceResolver(db, TimeProvider.System);
        await using var transaction = await db.Database.BeginTransactionAsync();
        try
        {
            await body(db, resolver);
        }
        finally
        {
            await transaction.RollbackAsync();
        }
    }

    private sealed class CommandCounter : DbCommandInterceptor
    {
        public int Count { get; set; }

        public override ValueTask<InterceptionResult<System.Data.Common.DbDataReader>> ReaderExecutingAsync(
            System.Data.Common.DbCommand command,
            CommandEventData eventData,
            InterceptionResult<System.Data.Common.DbDataReader> result,
            CancellationToken cancellationToken = default)
        {
            Count++;
            return base.ReaderExecutingAsync(command, eventData, result, cancellationToken);
        }
    }
}
