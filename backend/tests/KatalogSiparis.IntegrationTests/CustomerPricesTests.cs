using System.Globalization;
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Customers;
using KatalogSiparis.Application.Pricing;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using KatalogSiparis.Infrastructure.Persistence.Seed;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>
/// /api/v1/customers/{id}/prices. Testler kendi müşteri, ürün ve listelerini oluşturur; bitince siler
/// (ortak seed bozulmaz).
/// </summary>
[Collection(ApiTestGroup.Name)]
public sealed class CustomerPricesTests(ApiFactory factory) : IAsyncLifetime
{
    private const string Customers = "/api/v1/customers";

    private readonly List<int> _customers = [];
    private readonly List<int> _products = [];
    private readonly List<int> _lists = [];

    public Task InitializeAsync() => Task.CompletedTask;

    public async Task DisposeAsync()
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        await db.CustomerProductPrices.IgnoreQueryFilters()
            .Where(x => _customers.Contains(x.CustomerId) || _products.Contains(x.ProductId)).ExecuteDeleteAsync();
        await db.PriceListItems.IgnoreQueryFilters()
            .Where(x => _lists.Contains(x.PriceListId) || _products.Contains(x.ProductId)).ExecuteDeleteAsync();
        await db.Customers.IgnoreQueryFilters().Where(c => _customers.Contains(c.Id)).ExecuteDeleteAsync();
        await db.PriceLists.Where(l => _lists.Contains(l.Id)).ExecuteDeleteAsync();
        await db.Products.IgnoreQueryFilters().Where(p => _products.Contains(p.Id)).ExecuteDeleteAsync();
    }

    // ---------- 401 / 403 ----------

    [Fact]
    public async Task Without_token_returns_401_on_every_endpoint()
    {
        using var client = factory.CreateClient();

        var responses = new[]
        {
            await client.GetAsync($"{Customers}/1/prices"),
            await client.PutAsJsonAsync($"{Customers}/1/prices/1", new CustomerPriceInput(1m)),
            await client.DeleteAsync($"{Customers}/1/prices/1"),
        };

        responses.Should().OnlyContain(r => r.StatusCode == HttpStatusCode.Unauthorized);
    }

    [Theory]
    [InlineData(UserRole.Staff)]
    [InlineData(UserRole.SalesRep)]
    [InlineData(UserRole.Dealer)]
    public async Task Non_admin_roles_get_403_even_for_visible_customer(UserRole role)
    {
        using var client = await factory.CreateClientAsAsync(role);
        // Bayi kendi müşterisiyle, temsilci atanmış müşterisiyle de denenir.
        var customerId = await CustomerIdByCodeAsync(role == UserRole.SalesRep ? "C003" : "C001");

        var responses = new[]
        {
            await client.GetAsync($"{Customers}/{customerId}/prices"),
            await client.PutAsJsonAsync($"{Customers}/{customerId}/prices/1", new CustomerPriceInput(1m)),
            await client.DeleteAsync($"{Customers}/{customerId}/prices/1"),
        };

        foreach (var response in responses)
        {
            response.StatusCode.Should().Be(HttpStatusCode.Forbidden);
            (await response.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be("Bu işlem için yetkiniz yok.");
        }
    }

    // ---------- Upsert ----------

    [Fact]
    public async Task Upsert_adds_then_updates_single_row_returns_money_as_string_and_writes_audit()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CreateCustomerAsync(admin);
        var productId = await ProductIdAsync(1);

        var first = await admin.PutAsJsonAsync($"{Customers}/{customerId}/prices/{productId}", new CustomerPriceInput(70.5m));
        var second = await admin.PutAsJsonAsync($"{Customers}/{customerId}/prices/{productId}", new { price = "65" });

        first.StatusCode.Should().Be(HttpStatusCode.OK);
        var firstJson = await first.Content.ReadFromJsonAsync<JsonElement>();
        firstJson.GetProperty("price").ValueKind.Should().Be(JsonValueKind.String);
        firstJson.GetProperty("price").GetString().Should().Be("70.50");
        firstJson.GetProperty("productId").GetInt32().Should().Be(productId);
        firstJson.GetProperty("fallbackPrice").GetString().Should().NotBeNullOrEmpty();
        second.StatusCode.Should().Be(HttpStatusCode.OK);
        (await second.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("price").GetString().Should().Be("65.00");

        (await DbAsync(db => db.CustomerProductPrices.CountAsync(x => x.CustomerId == customerId))).Should().Be(1);
        var logs = await AuditAsync($"{customerId}:{productId}");
        logs.Select(a => a.Action).Should().BeEquivalentTo([CustomerPriceService.CreatedAction, CustomerPriceService.UpdatedAction]);
        logs.Should().OnlyContain(a => a.UserId != null);
        logs.Single(a => a.Action == CustomerPriceService.UpdatedAction).OldValues.Should().Contain("70.5");
    }

    [Theory]
    [InlineData("0")]
    [InlineData("-5")]
    [InlineData("10.123")]
    [InlineData("1000000.01")]
    [InlineData("abc")]
    public async Task Upsert_with_invalid_price_returns_400(string price)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CreateCustomerAsync(admin);
        var productId = await ProductIdAsync(1);

        var response = await admin.PutAsJsonAsync($"{Customers}/{customerId}/prices/{productId}", new { price });

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await DbAsync(db => db.CustomerProductPrices.CountAsync(x => x.CustomerId == customerId))).Should().Be(0);
    }

    [Fact]
    public async Task Upsert_accepts_maximum_price_and_inactive_product()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CreateCustomerAsync(admin);
        var inactive = await CreateProductAsync("Pasif Özel Ürün", isActive: false);

        var response = await admin.PutAsJsonAsync($"{Customers}/{customerId}/prices/{inactive}", new { price = "1000000.00" });

        response.StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Upsert_and_delete_return_404_for_unknown_or_deleted_customer_and_product()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CreateCustomerAsync(admin);
        var deletedCustomer = await CreateCustomerAsync(admin);
        (await admin.DeleteAsync($"{Customers}/{deletedCustomer}")).StatusCode.Should().Be(HttpStatusCode.NoContent);
        var deletedProduct = await CreateProductAsync("Silinmiş Özel Ürün");
        await SoftDeleteProductAsync(deletedProduct);
        var productId = await ProductIdAsync(1);
        var body = new CustomerPriceInput(10m);

        await ShouldBeProblemAsync(await admin.GetAsync($"{Customers}/2147483646/prices"), HttpStatusCode.NotFound, CustomerService.NotFoundMessage);
        await ShouldBeProblemAsync(await admin.GetAsync($"{Customers}/{deletedCustomer}/prices"), HttpStatusCode.NotFound, CustomerService.NotFoundMessage);
        await ShouldBeProblemAsync(await admin.PutAsJsonAsync($"{Customers}/2147483646/prices/{productId}", body), HttpStatusCode.NotFound, CustomerService.NotFoundMessage);
        await ShouldBeProblemAsync(await admin.PutAsJsonAsync($"{Customers}/{deletedCustomer}/prices/{productId}", body), HttpStatusCode.NotFound, CustomerService.NotFoundMessage);
        await ShouldBeProblemAsync(await admin.DeleteAsync($"{Customers}/{deletedCustomer}/prices/{productId}"), HttpStatusCode.NotFound, CustomerService.NotFoundMessage);
        await ShouldBeProblemAsync(await admin.PutAsJsonAsync($"{Customers}/{customerId}/prices/2147483646", body), HttpStatusCode.NotFound, CustomerPriceService.ProductNotFoundMessage);
        await ShouldBeProblemAsync(await admin.PutAsJsonAsync($"{Customers}/{customerId}/prices/{deletedProduct}", body), HttpStatusCode.NotFound, CustomerPriceService.ProductNotFoundMessage);
    }

    // ---------- Silme ----------

    [Fact]
    public async Task Delete_removes_price_then_404_and_writes_audit()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CreateCustomerAsync(admin);
        var productId = await ProductIdAsync(1);
        await admin.PutAsJsonAsync($"{Customers}/{customerId}/prices/{productId}", new CustomerPriceInput(10m));

        var deleted = await admin.DeleteAsync($"{Customers}/{customerId}/prices/{productId}");
        var again = await admin.DeleteAsync($"{Customers}/{customerId}/prices/{productId}");

        deleted.StatusCode.Should().Be(HttpStatusCode.NoContent);
        await ShouldBeProblemAsync(again, HttpStatusCode.NotFound, CustomerPriceService.PriceNotFoundMessage);
        (await AuditAsync($"{customerId}:{productId}")).Should().Contain(a => a.Action == CustomerPriceService.DeletedAction && a.OldValues!.Contains("10"));
    }

    // ---------- Liste ----------

    [Theory]
    [InlineData("pageSize=101")]
    [InlineData("pageSize=0")]
    [InlineData("page=0")]
    public async Task List_with_invalid_paging_returns_400(string query)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CreateCustomerAsync(admin);

        (await admin.GetAsync($"{Customers}/{customerId}/prices?{query}")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    [Fact]
    public async Task List_rejects_too_long_search()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CreateCustomerAsync(admin);

        (await admin.GetAsync($"{Customers}/{customerId}/prices?q={new string('a', 101)}")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    [Fact]
    public async Task List_is_ordered_by_name_paged_searches_turkish_and_hides_deleted_products()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CreateCustomerAsync(admin);
        var onarici = await ProductIdByNameAsync("Şampuan Onarıcı 400 ml");
        var sivi = await ProductIdByNameAsync("Sıvı Sabun 1 L");
        var gone = await CreateProductAsync("Kaybolacak Özel Ürün");
        foreach (var id in new[] { onarici, sivi, gone })
        {
            (await admin.PutAsJsonAsync($"{Customers}/{customerId}/prices/{id}", new CustomerPriceInput(10m))).StatusCode.Should().Be(HttpStatusCode.OK);
        }
        await SoftDeleteProductAsync(gone);

        var all = (await admin.GetFromJsonAsync<PagedResult<CustomerPriceDto>>($"{Customers}/{customerId}/prices"))!;
        var byTurkish = (await admin.GetFromJsonAsync<PagedResult<CustomerPriceDto>>($"{Customers}/{customerId}/prices?q={Uri.EscapeDataString("ŞAMPUAN ONARICI")}"))!;
        var pageTwo = (await admin.GetFromJsonAsync<PagedResult<CustomerPriceDto>>($"{Customers}/{customerId}/prices?page=2&pageSize=1"))!;

        all.TotalCount.Should().Be(2);
        all.Items.Select(i => i.ProductId).Should().Equal(sivi, onarici); // S, Ş'den önce
        all.Items.Should().OnlyContain(i => i.Barcode != "" && i.BrandName != "" && i.Price == 10m);
        byTurkish.Items.Select(i => i.ProductId).Should().Equal(onarici);
        pageTwo.Items.Select(i => i.ProductId).Should().Equal(onarici);
        pageTwo.TotalCount.Should().Be(2);
    }

    // ---------- Fallback ve katalog ----------

    [Fact]
    public async Task Fallback_is_customer_list_then_default_list_then_base()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateListAsync(admin, DateTimeOffset.UtcNow.AddDays(-1), null);
        var customerId = await CreateCustomerAsync(admin, list);
        var inCustomerList = await ProductIdAsync(1);   // seed: varsayılan listede de var
        var inDefaultOnly = await ProductIdAsync(10);   // seed: varsayılan listede 42.75
        var baseOnly = await CreateProductAsync("Sadece Temel Fiyat");
        await PutListItemAsync(admin, list, inCustomerList, "50.00");

        var a = await UpsertAsync(admin, customerId, inCustomerList, "40");
        var b = await UpsertAsync(admin, customerId, inDefaultOnly, "40");
        var c = await UpsertAsync(admin, customerId, baseOnly, "4");

        a.GetProperty("fallbackPrice").GetString().Should().Be("50.00");
        a.GetProperty("fallbackSource").GetString().Should().Be("CustomerList");
        b.GetProperty("fallbackPrice").GetString().Should().Be("42.75");
        b.GetProperty("fallbackSource").GetString().Should().Be("DefaultList");
        c.GetProperty("fallbackPrice").GetString().Should().Be("10.00");
        c.GetProperty("fallbackSource").GetString().Should().Be("Base");

        var listed = (await admin.GetFromJsonAsync<PagedResult<CustomerPriceDto>>($"{Customers}/{customerId}/prices"))!;
        listed.Items.Single(i => i.ProductId == inCustomerList).FallbackSource.Should().Be("CustomerList");
        listed.Items.Single(i => i.ProductId == baseOnly).FallbackSource.Should().Be("Base");
    }

    [Fact]
    public async Task Expired_customer_list_is_skipped_in_fallback()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var expired = await CreateListAsync(admin, DateTimeOffset.UtcNow.AddDays(-10), DateTimeOffset.UtcNow.AddDays(-1));
        var customerId = await CreateCustomerAsync(admin, expired);
        var productId = await ProductIdAsync(10);
        await PutListItemAsync(admin, expired, productId, "30.00");

        var dto = await UpsertAsync(admin, customerId, productId, "20");

        dto.GetProperty("fallbackPrice").GetString().Should().Be("42.75");
        dto.GetProperty("fallbackSource").GetString().Should().Be("DefaultList");
    }

    [Fact]
    public async Task Put_makes_catalog_return_special_price_and_delete_returns_to_fallback()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CreateCustomerAsync(admin);
        var productId = await ProductIdAsync(10);
        var barcode = SeedData.Products.Single(p => p.No == 10).Barcode;
        var url = $"/api/v1/products/{barcode}?customerId={customerId}";

        await UpsertAsync(admin, customerId, productId, "33.30");
        var special = await admin.GetFromJsonAsync<JsonElement>(url);
        await admin.DeleteAsync($"{Customers}/{customerId}/prices/{productId}");
        var back = await admin.GetFromJsonAsync<JsonElement>(url);

        special.GetProperty("priceSource").GetString().Should().Be("Special");
        special.GetProperty("price").GetString().Should().Be("33.30");
        back.GetProperty("priceSource").GetString().Should().Be("DefaultList");
        back.GetProperty("price").GetString().Should().Be("42.75");
    }

    // ---------- Yardımcılar ----------

    private static async Task<JsonElement> UpsertAsync(HttpClient admin, int customerId, int productId, string price)
    {
        var response = await admin.PutAsJsonAsync($"{Customers}/{customerId}/prices/{productId}", new { price });
        response.StatusCode.Should().Be(HttpStatusCode.OK);
        return await response.Content.ReadFromJsonAsync<JsonElement>();
    }

    private async Task<int> CreateCustomerAsync(HttpClient admin, int? priceListId = null)
    {
        var code = "Z" + Guid.NewGuid().ToString("N")[..10].ToUpperInvariant();
        var response = await admin.PostAsJsonAsync(Customers, new CustomerInput(code, "Özel Fiyat Test Müşterisi", PriceListId: priceListId));
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        var id = (await response.Content.ReadFromJsonAsync<CustomerDto>())!.Id;
        _customers.Add(id);
        return id;
    }

    private async Task<int> CreateListAsync(HttpClient admin, DateTimeOffset? from, DateTimeOffset? to)
    {
        var name = "Özel Fiyat Test Listesi " + Guid.NewGuid().ToString("N")[..12];
        var response = await admin.PostAsJsonAsync("/api/v1/price-lists", new PriceListInput(name, false, from, to));
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        var id = (await response.Content.ReadFromJsonAsync<PriceListDto>())!.Id;
        _lists.Add(id);
        return id;
    }

    private static async Task PutListItemAsync(HttpClient admin, int listId, int productId, string price) =>
        (await admin.PutAsJsonAsync($"/api/v1/price-lists/{listId}/items/{productId}", new { price })).StatusCode
            .Should().Be(HttpStatusCode.OK);

    private static async Task ShouldBeProblemAsync(HttpResponseMessage response, HttpStatusCode status, string title)
    {
        response.StatusCode.Should().Be(status);
        (await response.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be(title);
    }

    private async Task<T> DbAsync<T>(Func<AppDbContext, Task<T>> query)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await query(scope.ServiceProvider.GetRequiredService<AppDbContext>());
    }

    private Task<List<AuditLog>> AuditAsync(string entityId) =>
        DbAsync(db => db.AuditLogs.Where(a => a.Entity == nameof(CustomerProductPrice) && a.EntityId == entityId).ToListAsync());

    private Task<int> CustomerIdByCodeAsync(string code) =>
        DbAsync(db => db.Customers.Where(c => c.Code == code).Select(c => c.Id).SingleAsync());

    private Task<int> ProductIdAsync(int no)
    {
        var barcode = SeedData.Products.Single(p => p.No == no).Barcode;
        return DbAsync(db => db.Products.Where(p => p.Barcode == barcode).Select(p => p.Id).SingleAsync());
    }

    private Task<int> ProductIdByNameAsync(string name) =>
        DbAsync(db => db.Products.Where(p => p.Name == name).Select(p => p.Id).SingleAsync());

    private async Task<int> CreateProductAsync(string name, bool isActive = true)
    {
        var id = await DbAsync(async db =>
        {
            var template = await db.Products.FirstAsync(p => p.Barcode == SeedData.Products[0].Barcode);
            var product = new Product
            {
                Barcode = "8698" + Random.Shared.NextInt64(100_000_000, 999_999_999).ToString(CultureInfo.InvariantCulture),
                Name = name,
                Unit = "Adet",
                BrandId = template.BrandId,
                CategoryId = template.CategoryId,
                BasePrice = 10m,
                VatRate = 20m,
                IsActive = isActive,
            };
            db.Products.Add(product);
            await db.SaveChangesAsync();
            return product.Id;
        });
        _products.Add(id);
        return id;
    }

    private Task<int> SoftDeleteProductAsync(int id) => DbAsync(async db =>
    {
        var product = await db.Products.SingleAsync(p => p.Id == id);
        db.Products.Remove(product); // interceptor soft delete'e çevirir
        return await db.SaveChangesAsync();
    });
}
