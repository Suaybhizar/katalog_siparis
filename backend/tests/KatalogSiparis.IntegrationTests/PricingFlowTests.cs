using System.Globalization;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Customers;
using KatalogSiparis.Application.Pricing;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using KatalogSiparis.Infrastructure.Persistence.Seed;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>
/// Faz 4 bitti tanımı: fiyat önceliği uçtan uca (D-032). Fiyat verisi yalnızca yönetim uçlarıyla kurulur,
/// sonuç katalogdan (detay ve barkod listesi) okunur. Öncelik: özel → müşteri listesi → varsayılan liste → temel fiyat;
/// geçerlilik aralığı dışındaki liste atlanır. Ürün doğrudan veritabanına eklenir (ürün yönetimi Faz 6).
/// Test kendi kayıtlarını oluşturur ve bitince siler; ortak seed bozulmaz.
/// </summary>
[Collection(ApiTestGroup.Name)]
public sealed class PricingFlowTests(ApiFactory factory) : IAsyncLifetime
{
    private const string Customers = "/api/v1/customers";
    private const string PriceLists = "/api/v1/price-lists";

    private int? _productId;
    private int? _customerId;
    private int? _listId;
    private int? _dealerUserId;

    public Task InitializeAsync() => Task.CompletedTask;

    public async Task DisposeAsync()
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        if (_dealerUserId is { } userId)
        {
            await db.RefreshTokens.Where(t => t.UserId == userId).ExecuteDeleteAsync();
            await db.Users.Where(u => u.Id == userId).ExecuteDeleteAsync();
        }
        if (_productId is { } productId)
        {
            await db.CustomerProductPrices.IgnoreQueryFilters().Where(x => x.ProductId == productId).ExecuteDeleteAsync();
            await db.PriceListItems.IgnoreQueryFilters().Where(x => x.ProductId == productId).ExecuteDeleteAsync();
        }
        if (_customerId is { } customerId)
        {
            await db.Customers.IgnoreQueryFilters().Where(c => c.Id == customerId).ExecuteDeleteAsync();
        }
        if (_listId is { } listId)
        {
            await db.PriceListItems.IgnoreQueryFilters().Where(x => x.PriceListId == listId).ExecuteDeleteAsync();
            await db.PriceLists.Where(l => l.Id == listId).ExecuteDeleteAsync();
        }
        if (_productId is { } id)
        {
            await db.Products.IgnoreQueryFilters().Where(p => p.Id == id).ExecuteDeleteAsync();
        }
    }

    [Fact]
    public async Task Price_priority_follows_management_changes_end_to_end()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var (productId, barcode) = await CreateProductAsync(basePrice: 50m);
        var defaultListId = await DefaultListIdAsync(admin);
        var customerId = await CreateCustomerAsync(admin);

        // 1. Hiçbir listede yok → temel fiyat.
        await ShouldResolveAsync(admin, barcode, customerId, "50.00", "Base");

        // 2. Varsayılan listeye girdi → varsayılan liste.
        await PutAsync(admin, $"{PriceLists}/{defaultListId}/items/{productId}", "45.00");
        await ShouldResolveAsync(admin, barcode, customerId, "45.00", "DefaultList");

        // 3. Müşteriye kendi listesi atandı → müşteri listesi.
        var listId = await CreateListAsync(admin);
        await PutAsync(admin, $"{PriceLists}/{listId}/items/{productId}", "40.00");
        await AssignListAsync(admin, customerId, listId);
        await ShouldResolveAsync(admin, barcode, customerId, "40.00", "CustomerList");

        // 4. Özel fiyat → her şeyin önünde.
        await PutAsync(admin, $"{Customers}/{customerId}/prices/{productId}", "35.50");
        await ShouldResolveAsync(admin, barcode, customerId, "35.50", "Special");

        // 5. Özel fiyat silindi → müşteri listesine düşer.
        (await admin.DeleteAsync($"{Customers}/{customerId}/prices/{productId}")).StatusCode.Should().Be(HttpStatusCode.NoContent);
        await ShouldResolveAsync(admin, barcode, customerId, "40.00", "CustomerList");

        // 6. Müşteri listesinin süresi doldu → atlanır, varsayılan listeye düşer.
        var now = DateTimeOffset.UtcNow;
        await SetValidityAsync(admin, listId, now.AddDays(-10), now.AddDays(-1));
        await ShouldResolveAsync(admin, barcode, customerId, "45.00", "DefaultList");

        // 7. Henüz başlamamış liste de atlanır.
        await SetValidityAsync(admin, listId, now.AddDays(1), null);
        await ShouldResolveAsync(admin, barcode, customerId, "45.00", "DefaultList");

        // 8. Liste yeniden geçerli → müşteri listesi.
        await SetValidityAsync(admin, listId, now.AddDays(-1), now.AddDays(30));
        await ShouldResolveAsync(admin, barcode, customerId, "40.00", "CustomerList");

        // 9. Müşteri listesinden ve varsayılan listeden çıktı → temel fiyat.
        (await admin.DeleteAsync($"{PriceLists}/{listId}/items/{productId}")).StatusCode.Should().Be(HttpStatusCode.NoContent);
        (await admin.DeleteAsync($"{PriceLists}/{defaultListId}/items/{productId}")).StatusCode.Should().Be(HttpStatusCode.NoContent);
        await ShouldResolveAsync(admin, barcode, customerId, "50.00", "Base");

        // Müşteri olmadan (genel fiyat) özel fiyat ve müşteri listesi hiç devreye girmez.
        await PutAsync(admin, $"{Customers}/{customerId}/prices/{productId}", "30.00");
        var general = await admin.GetFromJsonAsync<JsonElement>($"/api/v1/products/{barcode}");
        general.GetProperty("price").GetString().Should().Be("50.00");
        general.GetProperty("priceSource").GetString().Should().Be("Base");
    }

    [Fact]
    public async Task Dealer_sees_own_special_price_and_cannot_switch_customer()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var (productId, barcode) = await CreateProductAsync(basePrice: 50m);
        var customerId = await CreateCustomerAsync(admin);
        await PutAsync(admin, $"{Customers}/{customerId}/prices/{productId}", "29.90");

        using var dealer = await CreateDealerClientAsync(customerId);
        var otherCustomerId = await DbAsync(db => db.Customers.Where(c => c.Code == "C001").Select(c => c.Id).SingleAsync());

        foreach (var url in new[] { $"/api/v1/products/{barcode}", $"/api/v1/products/{barcode}?customerId={otherCustomerId}" })
        {
            var product = await dealer.GetFromJsonAsync<JsonElement>(url);
            product.GetProperty("price").GetString().Should().Be("29.90", "bayi her zaman kendi müşterisinin fiyatını görür");
            product.GetProperty("priceSource").GetString().Should().Be("Special");
            product.TryGetProperty("basePrice", out _).Should().BeFalse("bayiye temel fiyat gönderilmez");
        }

        // Yönetim uçları bayiye kapalı.
        (await dealer.GetAsync($"{Customers}/{customerId}/prices")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await dealer.PutAsJsonAsync($"{Customers}/{customerId}/prices/{productId}", new { price = "1.00" }))
            .StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    // ---------- Yardımcılar ----------

    /// <summary>Hem ürün detayı hem barkod listesi (sepet yenileme yolu, D-033) aynı sonucu vermeli.</summary>
    private static async Task ShouldResolveAsync(HttpClient client, string barcode, int customerId, string price, string source)
    {
        var detail = await client.GetFromJsonAsync<JsonElement>($"/api/v1/products/{barcode}?customerId={customerId}");
        detail.GetProperty("price").GetString().Should().Be(price);
        detail.GetProperty("priceSource").GetString().Should().Be(source);

        var list = await client.GetFromJsonAsync<JsonElement>($"/api/v1/products?barcodes={barcode}&customerId={customerId}");
        var item = list.GetProperty("items").EnumerateArray().Single();
        item.GetProperty("price").GetString().Should().Be(price);
        item.GetProperty("priceSource").GetString().Should().Be(source);
    }

    private static async Task PutAsync(HttpClient admin, string url, string price) =>
        (await admin.PutAsJsonAsync(url, new { price })).StatusCode.Should().Be(HttpStatusCode.OK);

    private static async Task<int> DefaultListIdAsync(HttpClient admin)
    {
        var lists = await admin.GetFromJsonAsync<PagedResult<PriceListDto>>($"{PriceLists}?pageSize=100");
        var list = lists!.Items.Single(l => l.IsDefault);
        list.IsCurrentlyValid.Should().BeTrue("seed varsayılan listesi süresiz");
        return list.Id;
    }

    private async Task<int> CreateCustomerAsync(HttpClient admin)
    {
        var code = "F" + Guid.NewGuid().ToString("N")[..10].ToUpperInvariant();
        var response = await admin.PostAsJsonAsync(Customers, new CustomerInput(code, "Fiyat Akışı Test Müşterisi"));
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        _customerId = (await response.Content.ReadFromJsonAsync<CustomerDto>())!.Id;
        return _customerId.Value;
    }

    private async Task<int> CreateListAsync(HttpClient admin)
    {
        var name = "Fiyat Akışı Test Listesi " + Guid.NewGuid().ToString("N")[..12];
        var response = await admin.PostAsJsonAsync(PriceLists, new PriceListInput(name, false, null, null));
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        _listId = (await response.Content.ReadFromJsonAsync<PriceListDto>())!.Id;
        return _listId.Value;
    }

    private static async Task AssignListAsync(HttpClient admin, int customerId, int listId)
    {
        var customer = (await admin.GetFromJsonAsync<CustomerDto>($"{Customers}/{customerId}"))!;
        var response = await admin.PutAsJsonAsync($"{Customers}/{customerId}", new
        {
            title = customer.Title,
            isActive = true,
            priceListId = listId,
            rowVersion = customer.RowVersion,
        });
        response.StatusCode.Should().Be(HttpStatusCode.OK);
    }

    private static async Task SetValidityAsync(HttpClient admin, int listId, DateTimeOffset? from, DateTimeOffset? to)
    {
        var list = (await admin.GetFromJsonAsync<PriceListDto>($"{PriceLists}/{listId}"))!;
        var response = await admin.PutAsJsonAsync($"{PriceLists}/{listId}",
            new UpdatePriceListInput(list.Name, false, from, to, list.RowVersion));
        response.StatusCode.Should().Be(HttpStatusCode.OK);
    }

    private async Task<(int Id, string Barcode)> CreateProductAsync(decimal basePrice)
    {
        var product = await DbAsync(async db =>
        {
            var template = await db.Products.FirstAsync(p => p.Barcode == SeedData.Products[0].Barcode);
            var p = new Product
            {
                Barcode = "8697" + Random.Shared.NextInt64(100_000_000, 999_999_999).ToString(CultureInfo.InvariantCulture),
                Name = "Fiyat Akışı Ürünü " + Guid.NewGuid().ToString("N")[..8],
                Unit = "Adet",
                BrandId = template.BrandId,
                CategoryId = template.CategoryId,
                BasePrice = basePrice,
                VatRate = 20m,
                IsActive = true,
            };
            db.Products.Add(p);
            await db.SaveChangesAsync();
            return p;
        });
        _productId = product.Id;
        return (product.Id, product.Barcode);
    }

    private async Task<HttpClient> CreateDealerClientAsync(int customerId)
    {
        var password = TestAuth.NewPassword();
        var user = await DbAsync(async db =>
        {
            await using var scope = factory.Services.CreateAsyncScope();
            var u = new User
            {
                Email = $"bayi-{Guid.NewGuid():N}@katalog.local",
                FullName = "Fiyat Akışı Bayi",
                Role = UserRole.Dealer,
                CustomerId = customerId,
                IsActive = true,
                PasswordHash = scope.ServiceProvider.GetRequiredService<IPasswordHasher>().Hash(password),
            };
            db.Users.Add(u);
            await db.SaveChangesAsync();
            return u;
        });
        _dealerUserId = user.Id;

        var client = factory.CreateClient();
        var auth = await client.LoginAsync(user.Email, password);
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", auth.AccessToken);
        return client;
    }

    private async Task<T> DbAsync<T>(Func<AppDbContext, Task<T>> query)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await query(scope.ServiceProvider.GetRequiredService<AppDbContext>());
    }
}
