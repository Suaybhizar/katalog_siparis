using System.Globalization;
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using KatalogSiparis.Application.Products;
using KatalogSiparis.Domain.Common;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>
/// /api/v1/admin/products. Veritabanı ortak olduğu için eklenen ürünler her testten sonra silinir
/// (katalog testleri ilk sayfadaki seed ürünlerine bakıyor).
/// </summary>
[Collection(ApiTestGroup.Name)]
public sealed class ProductAdminTests(ApiFactory factory) : IAsyncLifetime
{
    private const string Path = "/api/v1/admin/products";
    private const string Catalog = "/api/v1/products";
    private const string StaleVersion = "AAAAAAAAAAA=";

    private readonly List<int> created = [];

    public Task InitializeAsync() => Task.CompletedTask;

    public async Task DisposeAsync()
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        db.Products.RemoveRange(await db.Products.Where(p => created.Contains(p.Id)).ToListAsync());
        await db.SaveChangesAsync();
    }

    // ---------- 401 / 403 ----------

    [Fact]
    public async Task Without_token_returns_401_on_every_endpoint()
    {
        using var client = factory.CreateClient();

        var responses = await CallAllAsync(client);

        responses.Should().OnlyContain(r => r.StatusCode == HttpStatusCode.Unauthorized);
    }

    [Theory]
    [InlineData(UserRole.Staff)]
    [InlineData(UserRole.SalesRep)]
    [InlineData(UserRole.Dealer)]
    public async Task Non_admin_roles_get_403_on_every_endpoint(UserRole role)
    {
        using var client = await factory.CreateClientAsAsync(role);

        var responses = await CallAllAsync(client);

        responses.Should().OnlyContain(r => r.StatusCode == HttpStatusCode.Forbidden);
    }

    // ---------- Ekleme ----------

    [Fact]
    public async Task Create_returns_201_with_location_and_product_is_in_catalog()
    {
        using var admin = await AdminAsync();
        var input = await NewInputAsync();

        var response = await admin.PostAsJsonAsync(Path, input);

        response.StatusCode.Should().Be(HttpStatusCode.Created, await response.Content.ReadAsStringAsync());
        var json = await response.Content.ReadFromJsonAsync<JsonElement>();
        var id = Track(json);
        response.Headers.Location!.AbsolutePath.Should().BeEquivalentTo($"{Path}/{id}");
        json.GetProperty("barcode").GetString().Should().Be(input.Barcode);
        json.GetProperty("basePrice").ValueKind.Should().Be(JsonValueKind.String);
        json.GetProperty("basePrice").GetString().Should().Be("12.50");
        json.GetProperty("brand").GetProperty("name").GetString().Should().NotBeNullOrEmpty();
        json.GetProperty("category").GetProperty("name").GetString().Should().NotBeNullOrEmpty();
        json.GetProperty("rowVersion").GetString().Should().NotBeNullOrEmpty();
        (await admin.GetAsync($"{Catalog}/{input.Barcode}")).StatusCode.Should().Be(HttpStatusCode.OK);
        (await admin.GetFromJsonAsync<JsonElement>($"{Path}/{id}")).GetProperty("name").GetString().Should().Be(input.Name);
        (await HasAuditAsync("Ürün eklendi", id)).Should().BeTrue();
    }

    [Fact]
    public async Task Invalid_input_is_400()
    {
        using var admin = await AdminAsync();
        var valid = await NewInputAsync();
        var badCheckDigit = valid.Barcode[..12] + (char)('0' + (valid.Barcode[12] - '0' + 1) % 10);

        await ShouldBeInvalidAsync(await admin.PostAsJsonAsync(Path, valid with { BasePrice = -1m }), "BasePrice");
        await ShouldBeInvalidAsync(await admin.PostAsJsonAsync(Path, valid with { Barcode = badCheckDigit }), "Barcode");
        await ShouldBeInvalidAsync(await admin.PostAsJsonAsync(Path, valid with { BrandId = int.MaxValue }), "BrandId");
    }

    [Fact]
    public async Task Active_duplicate_barcode_is_409()
    {
        using var admin = await AdminAsync();
        var input = await NewInputAsync();
        await CreateAsync(admin, input);

        var response = await admin.PostAsJsonAsync(Path, input);

        response.StatusCode.Should().Be(HttpStatusCode.Conflict);
    }

    [Fact]
    public async Task Deleted_barcode_is_restored_with_200_and_same_id()
    {
        using var admin = await AdminAsync();
        var input = await NewInputAsync();
        var first = await CreateAsync(admin, input);
        (await admin.DeleteAsync($"{Path}/{first.Id}")).StatusCode.Should().Be(HttpStatusCode.NoContent);

        var response = await admin.PostAsJsonAsync(Path, input);

        response.StatusCode.Should().Be(HttpStatusCode.OK, await response.Content.ReadAsStringAsync());
        (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetInt32().Should().Be(first.Id);
    }

    // ---------- Güncelleme ----------

    [Fact]
    public async Task Update_returns_200_keeps_barcode_and_writes_audit()
    {
        using var admin = await AdminAsync();
        var input = await NewInputAsync();
        var product = await CreateAsync(admin, input);

        var response = await admin.PutAsJsonAsync($"{Path}/{product.Id}", new
        {
            barcode = await NewBarcodeAsync(),
            name = input.Name + " Yeni",
            brandId = input.BrandId,
            categoryId = input.CategoryId,
            unit = "Kutu",
            packSize = 6,
            vatRate = 10m,
            basePrice = "15.75",
            isActive = true,
            rowVersion = product.RowVersion,
        });

        response.StatusCode.Should().Be(HttpStatusCode.OK, await response.Content.ReadAsStringAsync());
        var json = await response.Content.ReadFromJsonAsync<JsonElement>();
        json.GetProperty("barcode").GetString().Should().Be(input.Barcode);
        json.GetProperty("name").GetString().Should().Be(input.Name + " Yeni");
        json.GetProperty("basePrice").GetString().Should().Be("15.75");
        json.GetProperty("packSize").GetInt32().Should().Be(6);
        json.GetProperty("rowVersion").GetString().Should().NotBe(Convert.ToBase64String(product.RowVersion));
        (await HasAuditAsync(ProductAdminService.UpdatedAction, product.Id)).Should().BeTrue();
    }

    [Fact]
    public async Task Stale_row_version_is_409()
    {
        using var admin = await AdminAsync();
        var input = await NewInputAsync();
        var product = await CreateAsync(admin, input);
        var update = UpdateOf(input, product.RowVersion) with { BasePrice = 20m };
        (await admin.PutAsJsonAsync($"{Path}/{product.Id}", update)).StatusCode.Should().Be(HttpStatusCode.OK);

        var response = await admin.PutAsJsonAsync($"{Path}/{product.Id}", update with { BasePrice = 30m });

        response.StatusCode.Should().Be(HttpStatusCode.Conflict);
    }

    [Fact]
    public async Task Update_of_unknown_id_is_404_and_bad_input_is_400()
    {
        using var admin = await AdminAsync();
        var input = await NewInputAsync();
        var product = await CreateAsync(admin, input);
        var update = UpdateOf(input, product.RowVersion);

        (await admin.PutAsJsonAsync($"{Path}/{int.MaxValue}", update)).StatusCode.Should().Be(HttpStatusCode.NotFound);
        await ShouldBeInvalidAsync(await admin.PutAsJsonAsync($"{Path}/{product.Id}", update with { BrandId = int.MaxValue }), "BrandId");
        await ShouldBeInvalidAsync(await admin.PutAsJsonAsync($"{Path}/{product.Id}", update with { PackSize = 0 }), "PackSize");
    }

    // ---------- Liste ----------

    [Fact]
    public async Task Inactive_product_is_only_in_admin_list_and_filters_work()
    {
        using var admin = await AdminAsync();
        var tag = NewTag();
        var active = await CreateAsync(admin, await NewInputAsync($"Yönetim {tag} A"));
        var passive = await CreateAsync(admin, await NewInputAsync($"Yönetim {tag} B") with { IsActive = false });

        (await IdsAsync(admin, $"search={tag}")).Should().Equal(active.Id, passive.Id);
        (await IdsAsync(admin, $"search={tag.ToLowerInvariant()}&isActive=true")).Should().Equal(active.Id);
        (await IdsAsync(admin, $"search={tag}&isActive=false")).Should().Equal(passive.Id);
        (await IdsAsync(admin, $"search={passive.Barcode}")).Should().Equal(passive.Id);
        (await admin.GetAsync($"{Catalog}/{passive.Barcode}")).StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await admin.GetFromJsonAsync<JsonElement>($"{Catalog}?barcodes={passive.Barcode}"))
            .GetProperty("totalCount").GetInt32().Should().Be(0);

        var page = await admin.GetFromJsonAsync<JsonElement>($"{Path}?search={tag}&page=2&pageSize=1");
        page.GetProperty("totalCount").GetInt32().Should().Be(2);
        page.GetProperty("items").EnumerateArray().Single().GetProperty("id").GetInt32().Should().Be(passive.Id);
    }

    [Fact]
    public async Task Category_filter_includes_subcategories_and_brand_filter_applies()
    {
        using var admin = await AdminAsync();
        var tag = NewTag();
        var (parentId, childId, brandId, otherBrandId) = await DbAsync(async db =>
        {
            var parent = await db.Categories.Where(c => c.Name == "Cilt Bakımı").Select(c => c.Id).SingleAsync();
            var child = await db.Categories.Where(c => c.Name == "Güneş Bakımı").Select(c => c.Id).SingleAsync();
            var brands = await db.Brands.OrderBy(b => b.Id).Select(b => b.Id).Take(2).ToListAsync();
            return (parent, child, brands[0], brands[1]);
        });
        var product = await CreateAsync(admin, await NewInputAsync($"Ağaç {tag}") with { CategoryId = childId, BrandId = brandId });

        (await IdsAsync(admin, $"search={tag}&categoryId={parentId}&brandId={brandId}")).Should().Equal(product.Id);
        (await IdsAsync(admin, $"search={tag}&brandId={otherBrandId}")).Should().BeEmpty();
        (await IdsAsync(admin, $"search={tag}&categoryId={int.MaxValue}")).Should().BeEmpty();
    }

    [Theory]
    [InlineData("pageSize=101", "PageSize")]
    [InlineData("page=0", "Page")]
    [InlineData("page=2147483647&pageSize=100", "Page")]
    [InlineData("brandId=0", "BrandId")]
    public async Task Invalid_list_query_is_400(string query, string field)
    {
        using var admin = await AdminAsync();

        await ShouldBeInvalidAsync(await admin.GetAsync($"{Path}?{query}"), field);
    }

    // ---------- Silme ----------

    [Fact]
    public async Task Delete_is_204_soft_delete_with_audit()
    {
        using var admin = await AdminAsync();
        var product = await CreateAsync(admin, await NewInputAsync());

        var response = await admin.DeleteAsync($"{Path}/{product.Id}");

        response.StatusCode.Should().Be(HttpStatusCode.NoContent);
        (await admin.GetAsync($"{Path}/{product.Id}")).StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await admin.DeleteAsync($"{Path}/{product.Id}")).StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await IdsAsync(admin, $"search={product.Barcode}")).Should().BeEmpty();
        var stored = await DbAsync(db => db.Products.IgnoreQueryFilters().SingleAsync(p => p.Id == product.Id));
        stored.IsDeleted.Should().BeTrue();
        stored.DeletedAt.Should().NotBeNull();
        (await HasAuditAsync(ProductAdminService.DeletedAction, product.Id)).Should().BeTrue();
    }

    // ---------- Yardımcılar ----------

    private async Task<HttpResponseMessage[]> CallAllAsync(HttpClient client)
    {
        var input = await NewInputAsync();
        return
        [
            await client.GetAsync(Path),
            await client.GetAsync($"{Path}/1"),
            await client.PostAsJsonAsync(Path, input),
            await client.PutAsJsonAsync($"{Path}/1", UpdateOf(input, Convert.FromBase64String(StaleVersion))),
            await client.DeleteAsync($"{Path}/1"),
        ];
    }

    private Task<HttpClient> AdminAsync() => factory.CreateClientAsAsync(UserRole.Admin);

    private static string NewTag() => "ZZ" + Guid.NewGuid().ToString("N")[..10].ToUpperInvariant();

    private static Task<string> NewBarcodeAsync() => Task.FromResult(Ean13.WithCheckDigit(
        "2" + Random.Shared.NextInt64(10_000_000_000, 99_999_999_999).ToString(CultureInfo.InvariantCulture)));

    private async Task<ProductInput> NewInputAsync(string? name = null)
    {
        var (brandId, categoryId) = await DbAsync(async db => (
            await db.Brands.OrderBy(b => b.Id).Select(b => b.Id).FirstAsync(),
            await db.Categories.OrderBy(c => c.Id).Select(c => c.Id).FirstAsync()));
        return new ProductInput(
            await NewBarcodeAsync(), name ?? $"Yönetim {NewTag()}", brandId, categoryId, "Adet", 1, 20m, 12.5m);
    }

    private static UpdateProductInput UpdateOf(ProductInput input, byte[] rowVersion) => new(
        input.Name, input.BrandId, input.CategoryId, input.Unit, input.PackSize, input.VatRate, input.BasePrice,
        input.IsActive, rowVersion);

    private async Task<Created> CreateAsync(HttpClient admin, ProductInput input)
    {
        var response = await admin.PostAsJsonAsync(Path, input);
        response.StatusCode.Should().Be(HttpStatusCode.Created, await response.Content.ReadAsStringAsync());
        var json = await response.Content.ReadFromJsonAsync<JsonElement>();
        return new Created(Track(json), input.Barcode, json.GetProperty("rowVersion").GetBytesFromBase64());
    }

    private int Track(JsonElement product)
    {
        var id = product.GetProperty("id").GetInt32();
        created.Add(id);
        return id;
    }

    private static async Task<List<int>> IdsAsync(HttpClient admin, string query)
    {
        var page = await admin.GetFromJsonAsync<JsonElement>($"{Path}?{query}");
        return page.GetProperty("items").EnumerateArray().Select(i => i.GetProperty("id").GetInt32()).ToList();
    }

    private static async Task ShouldBeInvalidAsync(HttpResponseMessage response, string field)
    {
        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        var problem = await response.Content.ReadFromJsonAsync<JsonElement>();
        problem.GetProperty("errors").TryGetProperty(field, out _).Should().BeTrue($"{field} alanında hata olmalı");
    }

    private Task<bool> HasAuditAsync(string action, int productId)
    {
        var id = productId.ToString(CultureInfo.InvariantCulture);
        return DbAsync(db => db.AuditLogs.AnyAsync(
            a => a.Action == action && a.Entity == nameof(Product) && a.EntityId == id && a.UserId != null));
    }

    private async Task<T> DbAsync<T>(Func<AppDbContext, Task<T>> query)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await query(scope.ServiceProvider.GetRequiredService<AppDbContext>());
    }

    private sealed record Created(int Id, string Barcode, byte[] RowVersion);
}
