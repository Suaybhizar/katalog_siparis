using System.Globalization;
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using KatalogSiparis.Infrastructure.Persistence.Seed;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>
/// GET /api/v1/offline/customer-prices (D-050): yetki, doğrulama, temsilci kapsamı, kişisel veri taşınmaması,
/// katalogla fiyat eşitliği ve sayfalama. Test kendi kayıtlarını oluşturur ve bitince siler.
/// </summary>
[Collection(ApiTestGroup.Name)]
public sealed class OfflinePricesTests(ApiFactory factory) : IAsyncLifetime
{
    private const string Path = "/api/v1/offline/customer-prices";

    private readonly List<int> _customerIds = [];
    private readonly List<int> _productIds = [];
    private readonly List<int> _listIds = [];
    private readonly List<int> _userIds = [];

    public Task InitializeAsync() => Task.CompletedTask;

    public async Task DisposeAsync()
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        await db.CustomerProductPrices.IgnoreQueryFilters()
            .Where(x => _customerIds.Contains(x.CustomerId) || _productIds.Contains(x.ProductId)).ExecuteDeleteAsync();
        await db.PriceListItems.IgnoreQueryFilters()
            .Where(x => _listIds.Contains(x.PriceListId) || _productIds.Contains(x.ProductId)).ExecuteDeleteAsync();
        await db.Customers.IgnoreQueryFilters().Where(c => _customerIds.Contains(c.Id)).ExecuteDeleteAsync();
        await db.PriceLists.IgnoreQueryFilters().Where(l => _listIds.Contains(l.Id)).ExecuteDeleteAsync();
        await db.Products.IgnoreQueryFilters().Where(p => _productIds.Contains(p.Id)).ExecuteDeleteAsync();
        await db.Users.IgnoreQueryFilters().Where(u => _userIds.Contains(u.Id)).ExecuteDeleteAsync();
    }

    // ---------- Yetki ve doğrulama ----------

    [Fact]
    public async Task Without_token_returns_401()
    {
        using var client = factory.CreateClient();

        (await client.GetAsync(Path)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Theory]
    [InlineData(UserRole.Admin)]
    [InlineData(UserRole.Staff)]
    [InlineData(UserRole.Dealer)]
    public async Task Other_roles_get_403(UserRole role)
    {
        using var client = await factory.CreateClientAsAsync(role);

        (await client.GetAsync(Path)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    [Theory]
    [InlineData("?pageSize=0")]
    [InlineData("?pageSize=21")]
    [InlineData("?page=0")]
    public async Task Invalid_paging_returns_400(string query)
    {
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);

        (await rep.GetAsync(Path + query)).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    // ---------- Kapsam ve kişisel veri ----------

    [Fact]
    public async Task Returns_only_own_active_customers()
    {
        var repId = await SeedRepIdAsync();
        var otherRep = await factory.CreateUserAsync(TestAuth.NewPassword(), UserRole.SalesRep);
        _userIds.Add(otherRep.Id);
        var own = await CreateCustomerAsync(repId);
        var passive = await CreateCustomerAsync(repId, isActive: false);
        var deleted = await CreateCustomerAsync(repId, isDeleted: true);
        var others = await CreateCustomerAsync(otherRep.Id);
        var unassigned = await CreateCustomerAsync(null);
        var expected = await DbAsync(db => db.Customers
            .Where(c => c.SalesRepUserId == repId && c.IsActive && !c.IsDeleted)
            .Select(c => c.Id)
            .ToListAsync());
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);

        var ids = (await AllCustomersAsync(rep, 20)).Select(Id).ToList();

        ids.Should().BeEquivalentTo(expected);
        ids.Should().Contain(own).And.NotContain([passive, deleted, others, unassigned]);
    }

    [Fact]
    public async Task Response_has_no_personal_data()
    {
        var id = await CreateCustomerAsync(await SeedRepIdAsync());
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);

        var customers = await AllCustomersAsync(rep, 20);

        customers.Select(Id).Should().Contain(id);
        foreach (var customer in customers)
        {
            customer.EnumerateObject().Select(p => p.Name).Should().BeEquivalentTo("id", "code", "title", "city", "prices");
            customer.GetRawText().Should().NotContainAny("taxNumber", "taxOffice", "phone", "email", "address");
        }
    }

    // ---------- Fiyatlar ----------

    [Fact]
    public async Task Offline_prices_give_the_same_result_as_catalog_for_every_customer_and_product()
    {
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);
        var customers = await AllCustomersAsync(rep, 20);
        var general = await CatalogAsync(rep, null);
        var sources = new HashSet<string>();
        general.Should().NotBeEmpty();
        customers.Should().NotBeEmpty();

        foreach (var customer in customers)
        {
            var rows = Prices(customer);
            var catalog = await CatalogAsync(rep, Id(customer));
            sources.UnionWith(rows.Values.Select(r => r.Source));

            catalog.Keys.Should().BeEquivalentTo(general.Keys);
            rows.Keys.Should().BeSubsetOf(catalog.Keys);
            foreach (var (barcode, expected) in catalog)
            {
                var offline = rows.TryGetValue(barcode, out var row) ? row : general[barcode];
                offline.Should().Be(expected, "müşteri {0}, ürün {1}", Id(customer), barcode);
            }
        }

        // Karşılaştırma anlamlı: seed hem özel fiyat hem müşteri listesi satırı sağlıyor.
        sources.Should().BeEquivalentTo("Special", "CustomerList");
    }

    [Fact]
    public async Task Expired_customer_list_produces_no_rows()
    {
        var (productId, barcode) = await CreateProductAsync(isActive: true);
        var listId = await CreateListAsync(productId, validTo: DateTime.UtcNow.AddDays(-1));
        var customerId = await CreateCustomerAsync(await SeedRepIdAsync(), priceListId: listId);
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);

        Prices(await CustomerAsync(rep, customerId)).Should().BeEmpty();

        // Aynı liste geçerli olunca satır gelir: boşluğun nedeni süre.
        await DbAsync(db => db.PriceLists.Where(l => l.Id == listId)
            .ExecuteUpdateAsync(s => s.SetProperty(l => l.ValidTo, DateTime.UtcNow.AddDays(1))));
        Prices(await CustomerAsync(rep, customerId)).Should().ContainSingle()
            .Which.Should().Be(new KeyValuePair<string, (string, string)>(barcode, ("12.50", "CustomerList")));
    }

    [Fact]
    public async Task Passive_product_prices_are_not_included()
    {
        var (activeId, activeBarcode) = await CreateProductAsync(isActive: true);
        var (passiveSpecialId, _) = await CreateProductAsync(isActive: false);
        var (passiveListedId, _) = await CreateProductAsync(isActive: false);
        var listId = await CreateListAsync(passiveListedId, validTo: null);
        var customerId = await CreateCustomerAsync(await SeedRepIdAsync(), priceListId: listId);
        await DbAsync(async db =>
        {
            db.CustomerProductPrices.AddRange(
                new CustomerProductPrice { CustomerId = customerId, ProductId = activeId, Price = 9.90m },
                new CustomerProductPrice { CustomerId = customerId, ProductId = passiveSpecialId, Price = 8.80m });
            return await db.SaveChangesAsync();
        });
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);

        var rows = Prices(await CustomerAsync(rep, customerId));

        rows.Keys.Should().Equal(activeBarcode);
    }

    // ---------- Sayfalama ----------

    [Fact]
    public async Task Paging_visits_every_customer_once()
    {
        var repId = await SeedRepIdAsync();
        await CreateCustomerAsync(repId);
        var expected = await DbAsync(db => db.Customers
            .Where(c => c.SalesRepUserId == repId && c.IsActive)
            .Select(c => c.Id)
            .ToListAsync());
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);
        var ids = new List<int>();

        for (var page = 1; page <= expected.Count; page++)
        {
            var result = await rep.GetFromJsonAsync<JsonElement>($"{Path}?page={page}&pageSize=1");
            result.GetProperty("totalCount").GetInt32().Should().Be(expected.Count);
            ids.Add(Id(result.GetProperty("items").EnumerateArray().Single()));
        }

        ids.Should().OnlyHaveUniqueItems().And.BeEquivalentTo(expected);
        var beyond = await rep.GetFromJsonAsync<JsonElement>($"{Path}?page={expected.Count + 1}&pageSize=1");
        beyond.GetProperty("items").GetArrayLength().Should().Be(0);
    }

    // ---------- Yardımcılar ----------

    private static int Id(JsonElement customer) => customer.GetProperty("id").GetInt32();

    private static Dictionary<string, (string Price, string Source)> Prices(JsonElement customer) =>
        customer.GetProperty("prices").EnumerateArray().ToDictionary(
            p => p.GetProperty("barcode").GetString()!,
            p => (p.GetProperty("price").GetString()!, p.GetProperty("priceSource").GetString()!));

    private static async Task<List<JsonElement>> AllCustomersAsync(HttpClient client, int pageSize) =>
        await AllItemsAsync(client, $"{Path}?pageSize={pageSize}");

    private static async Task<JsonElement> CustomerAsync(HttpClient client, int customerId) =>
        (await AllCustomersAsync(client, 20)).Single(c => Id(c) == customerId);

    private static async Task<Dictionary<string, (string Price, string Source)>> CatalogAsync(HttpClient client, int? customerId)
    {
        var url = "/api/v1/products?pageSize=100" + (customerId is { } id ? $"&customerId={id}" : "");
        return (await AllItemsAsync(client, url)).ToDictionary(
            p => p.GetProperty("barcode").GetString()!,
            p => (p.GetProperty("price").GetString()!, p.GetProperty("priceSource").GetString()!));
    }

    private static async Task<List<JsonElement>> AllItemsAsync(HttpClient client, string url)
    {
        var items = new List<JsonElement>();
        for (var page = 1; ; page++)
        {
            var result = await client.GetFromJsonAsync<JsonElement>($"{url}&page={page}");
            items.AddRange(result.GetProperty("items").EnumerateArray());
            if (items.Count >= result.GetProperty("totalCount").GetInt32() || result.GetProperty("items").GetArrayLength() == 0)
            {
                return items;
            }
        }
    }

    private Task<int> SeedRepIdAsync()
    {
        var email = TestAuth.SeedEmail(UserRole.SalesRep);
        return DbAsync(db => db.Users.Where(u => u.Email == email).Select(u => u.Id).SingleAsync());
    }

    private async Task<int> CreateCustomerAsync(int? salesRepId, bool isActive = true, bool isDeleted = false, int? priceListId = null)
    {
        var customer = new Customer
        {
            Code = "O" + Guid.NewGuid().ToString("N")[..10].ToUpperInvariant(),
            Title = "Çevrimdışı Test Müşterisi",
            TaxNumber = "1234567890",
            TaxOffice = "Test",
            Phone = "05000000000",
            Email = "musteri@katalog.local",
            Address = "Test Sokak 1",
            SalesRepUserId = salesRepId,
            PriceListId = priceListId,
            IsActive = isActive,
            IsDeleted = isDeleted,
        };
        await DbAsync(async db =>
        {
            db.Customers.Add(customer);
            return await db.SaveChangesAsync();
        });
        _customerIds.Add(customer.Id);
        return customer.Id;
    }

    private async Task<int> CreateListAsync(int productId, DateTime? validTo)
    {
        var list = new PriceList { Name = "Çevrimdışı Test Listesi " + Guid.NewGuid().ToString("N")[..12], ValidTo = validTo };
        list.Items.Add(new PriceListItem { ProductId = productId, Price = 12.50m });
        await DbAsync(async db =>
        {
            db.PriceLists.Add(list);
            return await db.SaveChangesAsync();
        });
        _listIds.Add(list.Id);
        return list.Id;
    }

    private async Task<(int Id, string Barcode)> CreateProductAsync(bool isActive)
    {
        var product = await DbAsync(async db =>
        {
            var template = await db.Products.FirstAsync(p => p.Barcode == SeedData.Products[0].Barcode);
            var p = new Product
            {
                Barcode = "8696" + Random.Shared.NextInt64(100_000_000, 999_999_999).ToString(CultureInfo.InvariantCulture),
                Name = "Çevrimdışı Test Ürünü " + Guid.NewGuid().ToString("N")[..8],
                Unit = "Adet",
                BrandId = template.BrandId,
                CategoryId = template.CategoryId,
                BasePrice = 50m,
                VatRate = 20m,
                IsActive = isActive,
            };
            db.Products.Add(p);
            await db.SaveChangesAsync();
            return p;
        });
        _productIds.Add(product.Id);
        return (product.Id, product.Barcode);
    }

    private async Task<T> DbAsync<T>(Func<AppDbContext, Task<T>> query)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await query(scope.ServiceProvider.GetRequiredService<AppDbContext>());
    }
}
