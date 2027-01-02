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
/// GET /products, /products/{barcode}, /brands, /categories ve ürün görselleri.
/// Paylaşılan veritabanında başka testler de ürün eklediği için sayılar seed'e değil veritabanına göre doğrulanır.
/// </summary>
[Collection(ApiTestGroup.Name)]
public sealed class CatalogTests(ApiFactory factory)
{
    private const string Products = "/api/v1/products";

    // ---------- Kimlik ve doğrulama ----------

    [Theory]
    [InlineData(Products)]
    [InlineData(Products + "/8690000000012")]
    [InlineData("/api/v1/brands")]
    [InlineData("/api/v1/categories")]
    public async Task Catalog_requires_a_token(string path)
    {
        using var client = factory.CreateClient();

        var response = await client.GetAsync(path);

        response.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Theory]
    [InlineData("pageSize=101", "PageSize")]
    [InlineData("page=0", "Page")]
    [InlineData("page=2147483647&pageSize=100", "Page")]
    [InlineData("sort=price", "Sort")]
    [InlineData("sort=PRICEASC", "Sort")]
    [InlineData("barcodes=abc", "Barcodes")]
    [InlineData("customerId=0", "CustomerId")]
    public async Task Invalid_query_is_400(string query, string field)
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Admin);

        var response = await client.GetAsync($"{Products}?{query}");

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        var problem = await response.Content.ReadFromJsonAsync<JsonElement>();
        problem.GetProperty("errors").TryGetProperty(field, out _).Should().BeTrue($"{field} alanında hata olmalı");
    }

    [Fact]
    public async Task Too_long_search_and_too_many_barcodes_are_400()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Admin);
        var barcodes = string.Join(',', Enumerable.Range(0, 101).Select(i => (8690000001000L + i).ToString(CultureInfo.InvariantCulture)));

        (await client.GetAsync($"{Products}?search={new string('a', 101)}")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await client.GetAsync($"{Products}?barcodes={barcodes}")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    [Fact]
    public async Task Product_carries_its_id_matching_the_database()
    {
        // Yönetim ekranı katalogdan bulduğu ürünün fiyatını /price-lists/{id}/items/{productId} ile yazar.
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var barcode = SeedData.Products[0].Barcode;

        var detail = await admin.GetFromJsonAsync<JsonElement>($"{Products}/{barcode}");
        var listed = (await admin.GetFromJsonAsync<JsonElement>($"{Products}?barcodes={barcode}"))
            .GetProperty("items").EnumerateArray().Single();

        await using var scope = factory.Services.CreateAsyncScope();
        var expected = await scope.ServiceProvider.GetRequiredService<AppDbContext>().Products
            .Where(p => p.Barcode == barcode).Select(p => p.Id).SingleAsync();
        detail.GetProperty("id").GetInt32().Should().Be(expected);
        listed.GetProperty("id").GetInt32().Should().Be(expected);
    }

    [Fact]
    public async Task Unknown_barcode_is_404()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Admin);

        var response = await client.GetAsync($"{Products}/0000000000000");

        response.StatusCode.Should().Be(HttpStatusCode.NotFound);
    }

    // ---------- Liste, sayfalama, filtre ----------

    [Fact]
    public async Task Pages_cover_all_active_products_without_overlap()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Staff);
        var activeCount = await DbAsync(db => db.Products.CountAsync(p => p.IsActive));

        var first = await ListAsync(client, "page=1&pageSize=20");
        var second = await ListAsync(client, "page=2&pageSize=20");

        first.TotalCount.Should().Be(activeCount);
        first.Items.Should().HaveCount(20);
        first.Items.Select(i => i.Barcode).Should().NotIntersectWith(second.Items.Select(i => i.Barcode));
        (await ListAsync(client, "pageSize=100")).Items.Should().HaveCount(Math.Min(activeCount, 100));
    }

    [Fact]
    public async Task Default_order_is_turkish_alphabetical()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Staff);

        var names = (await ListAsync(client, "pageSize=100")).Items.Select(i => i.Name).ToList();

        names.Should().BeInAscendingOrder(StringComparer.Create(CultureInfo.GetCultureInfo("tr-TR"), ignoreCase: true));
        // Ç, C ile D arasında; Ş, S'den sonra (Latin sıralamasında Ş, S ile karışırdı).
        names.IndexOf("Çocuk Güneş Kremi SPF 50+ 100 ml").Should().BeLessThan(names.IndexOf("Deodorant Erkek 150 ml"));
        names.IndexOf("Şampuan Onarıcı 400 ml").Should().BeGreaterThan(names.IndexOf("Sıvı Sabun 1 L"));
    }

    [Fact]
    public async Task Category_filter_includes_subcategories()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Staff);
        var (skinId, sunId) = await DbAsync(async db => (
            await db.Categories.Where(c => c.Name == "Cilt Bakımı").Select(c => c.Id).SingleAsync(),
            await db.Categories.Where(c => c.Name == "Güneş Bakımı").Select(c => c.Id).SingleAsync()));

        var result = await ListAsync(client, $"categoryId={skinId}&pageSize=100");

        result.Items.Should().OnlyContain(i => i.Category.Id == skinId || i.Category.Id == sunId);
        result.Items.Should().Contain(i => i.Category.Id == sunId, "Güneş Bakımı, Cilt Bakımı'nın alt kategorisi");
        result.Items.Should().Contain(i => i.Barcode == SeedBarcode(1));
    }

    [Fact]
    public async Task Brand_filter()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Staff);
        var brandId = await DbAsync(db => db.Brands.Where(b => b.Name == "Örnek Marka C").Select(b => b.Id).SingleAsync());

        var result = await ListAsync(client, $"brandId={brandId}&pageSize=100");

        result.Items.Should().NotBeEmpty().And.OnlyContain(i => i.Brand.Id == brandId && i.Brand.Name == "Örnek Marka C");
    }

    [Theory]
    [InlineData("sampuan")]
    [InlineData("ŞAMPUAN")]
    [InlineData("Şampuan")]
    [InlineData("  sampuan  ")]
    public async Task Search_ignores_turkish_letters_and_case(string term)
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Staff);

        var barcodes = await SearchAsync(client, term);

        barcodes.Should().Contain([SeedBarcode(4), SeedBarcode(16)]);
    }

    [Theory]
    [InlineData("ıslak", 19)]
    [InlineData("ISLAK", 19)]
    [InlineData("islak", 19)]
    [InlineData("GOZ", 22)]
    [InlineData("göz kalemi", 22)]
    [InlineData("cocuk", 15)]
    public async Task Search_handles_dotted_and_dotless_i_and_ascii_spelling(string term, int productNo)
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Staff);

        (await SearchAsync(client, term)).Should().Contain(SeedBarcode(productNo));
    }

    [Fact]
    public async Task Search_matches_brand_name()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Staff);

        var result = await ListAsync(client, "search=ornek%20marka%20c&pageSize=100");

        result.Items.Should().Contain(i => i.Barcode == SeedBarcode(4));
        result.Items.Should().NotContain(i => i.Barcode == SeedBarcode(1), "Marka A ürünü");
    }

    [Fact]
    public async Task Search_by_barcode_prefix()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Staff);

        var barcodes = await SearchAsync(client, "86900000001");

        barcodes.Should().Contain(Enumerable.Range(10, 10).Select(SeedBarcode));
        barcodes.Should().NotContain(SeedBarcode(1));
    }

    [Theory]
    [InlineData("%")]
    [InlineData("_")]
    [InlineData("[")]
    public async Task Like_wildcards_are_plain_characters(string term)
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Staff);

        var result = await ListAsync(client, "search=" + Uri.EscapeDataString(term));

        result.TotalCount.Should().Be(0);
    }

    [Fact]
    public async Task Barcodes_filter_returns_only_requested_products()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Staff);

        var result = await ListAsync(client, $"barcodes={SeedBarcode(3)},{SeedBarcode(7)}, {SeedBarcode(3)}");

        result.Items.Select(i => i.Barcode).Should().BeEquivalentTo([SeedBarcode(3), SeedBarcode(7)]);
    }

    [Fact]
    public async Task Inactive_product_is_hidden()
    {
        var barcode = await DbAsync(async db =>
        {
            var template = await db.Products.FirstAsync(p => p.Barcode == SeedBarcode(1));
            var product = new Product
            {
                Barcode = "8697" + Random.Shared.NextInt64(100_000_000, 999_999_999).ToString(CultureInfo.InvariantCulture),
                Name = "Pasif Ürün Testi",
                Unit = "Adet",
                BrandId = template.BrandId,
                CategoryId = template.CategoryId,
                BasePrice = 10m,
                VatRate = 20m,
                IsActive = false,
            };
            db.Products.Add(product);
            await db.SaveChangesAsync();
            return product.Barcode;
        });
        using var client = await factory.CreateClientAsAsync(UserRole.Admin);

        (await client.GetAsync($"{Products}/{barcode}")).StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await ListAsync(client, $"barcodes={barcode}")).TotalCount.Should().Be(0);
    }

    // ---------- Fiyat ve nesne bazlı yetki ----------

    [Fact]
    public async Task Money_is_a_string_with_two_decimals_and_has_image_url()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Admin);

        var json = await client.GetFromJsonAsync<JsonElement>($"{Products}/{SeedBarcode(10)}");

        json.GetProperty("price").ValueKind.Should().Be(JsonValueKind.String);
        json.GetProperty("price").GetString().Should().Be("42.75");
        json.GetProperty("basePrice").GetString().Should().Be("42.75");
        json.GetProperty("priceSource").GetString().Should().Be("DefaultList");
        json.GetProperty("vatRate").ValueKind.Should().Be(JsonValueKind.Number);
        json.GetProperty("imageUrl").GetString().Should().EndWith($"/images/products/{SeedBarcode(10)}.jpg")
            .And.StartWith("http");
    }

    [Fact]
    public async Task Admin_sees_customer_specific_price()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Admin);
        var c001 = await CustomerIdAsync("C001");

        var product = await GetAsync(client, $"{Products}/{SeedBarcode(1)}?customerId={c001}");

        product.Price.Should().Be("75.00");
        product.PriceSource.Should().Be("Special");
        product.BasePrice.Should().Be("89.90");
    }

    [Fact]
    public async Task Admin_with_unknown_customer_is_404()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Admin);

        (await client.GetAsync($"{Products}?customerId={int.MaxValue}")).StatusCode.Should().Be(HttpStatusCode.NotFound);
    }

    [Fact]
    public async Task Dealer_always_gets_own_prices_and_never_base_price()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Dealer);
        var otherCustomer = await CustomerIdAsync("C005");

        // Başka müşteri istese de kendi (C001) fiyatı gelir.
        var raw = await client.GetFromJsonAsync<JsonElement>($"{Products}/{SeedBarcode(1)}?customerId={otherCustomer}");
        var list = await client.GetFromJsonAsync<JsonElement>($"{Products}?customerId={otherCustomer}&pageSize=100");

        raw.GetProperty("price").GetString().Should().Be("75.00");
        raw.TryGetProperty("basePrice", out _).Should().BeFalse("bayi genel fiyatı görmemeli");
        var items = list.GetProperty("items").EnumerateArray().ToList();
        items.Should().NotBeEmpty();
        items.Count(i => i.TryGetProperty("basePrice", out _)).Should().Be(0, "listede de genel fiyat olmamalı");
    }

    [Fact]
    public async Task Sales_rep_sees_assigned_customer_prices()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.SalesRep);
        var c003 = await CustomerIdAsync("C003");

        var product = await GetAsync(client, $"{Products}/{SeedBarcode(3)}?customerId={c003}");

        product.Price.Should().Be("139.00");
    }

    [Fact]
    public async Task Sales_rep_cannot_price_for_unassigned_or_unknown_customer()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.SalesRep);
        var c004 = await CustomerIdAsync("C004");

        (await client.GetAsync($"{Products}?customerId={c004}")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await client.GetAsync($"{Products}/{SeedBarcode(1)}?customerId={c004}")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        // Var olmayan müşteri de 403: müşterinin varlığı sızdırılmaz.
        (await client.GetAsync($"{Products}?customerId={int.MaxValue}")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    [Theory]
    [InlineData("priceAsc")]
    [InlineData("priceDesc")]
    public async Task Price_sort_uses_resolved_customer_price(string sort)
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Admin);
        var c001 = await CustomerIdAsync("C001");

        var items = (await ListAsync(client, $"customerId={c001}&sort={sort}&pageSize=100")).Items;
        var prices = items.Select(i => decimal.Parse(i.Price, CultureInfo.InvariantCulture)).ToList();

        if (sort == "priceAsc")
        {
            prices.Should().BeInAscendingOrder();
        }
        else
        {
            prices.Should().BeInDescendingOrder();
        }

        // Ürün 1'in genel fiyatı 89,90 ama C001'e 75,00: sıra özel fiyata göre olmalı.
        var product1 = items.Single(i => i.Barcode == SeedBarcode(1));
        product1.Price.Should().Be("75.00");
    }

    // ---------- Marka, kategori ----------

    [Fact]
    public async Task Brands_are_listed_alphabetically()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Dealer);

        var brands = await client.GetFromJsonAsync<List<BrandItem>>("/api/v1/brands");

        brands!.Select(b => b.Name).Should().ContainInOrder(SeedData.Brands);
    }

    [Fact]
    public async Task Categories_include_parent_ids()
    {
        using var client = await factory.CreateClientAsAsync(UserRole.Dealer);

        var categories = (await client.GetFromJsonAsync<List<CategoryItem>>("/api/v1/categories"))!;

        var skin = categories.Single(c => c.Name == "Cilt Bakımı");
        categories.Single(c => c.Name == "Güneş Bakımı").ParentId.Should().Be(skin.Id);
        skin.ParentId.Should().BeNull();
    }

    // ---------- Görseller ----------

    [Fact]
    public async Task Product_image_is_served_anonymously_with_cors()
    {
        var fileName = SeedBarcode(2) + ".jpg";
        Directory.CreateDirectory(factory.ImagesRoot);
        await File.WriteAllBytesAsync(Path.Combine(factory.ImagesRoot, fileName), [0xFF, 0xD8, 0xFF, 0xD9]);
        using var client = factory.CreateClient();
        using var request = new HttpRequestMessage(HttpMethod.Get, $"/images/products/{fileName}");
        request.Headers.Add("Origin", "http://localhost:5555");

        var response = await client.SendAsync(request);

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        response.Content.Headers.ContentType!.MediaType.Should().Be("image/jpeg");
        response.Headers.GetValues("Access-Control-Allow-Origin").Should().Contain("http://localhost:5555");
        response.Headers.GetValues("X-Content-Type-Options").Should().Contain("nosniff");
    }

    [Theory]
    [InlineData("notes.txt")]
    [InlineData("..%2Fsecret.jpg")]
    [InlineData("missing.jpg")]
    public async Task Only_existing_image_files_are_served(string fileName)
    {
        Directory.CreateDirectory(factory.ImagesRoot);
        await File.WriteAllTextAsync(Path.Combine(factory.ImagesRoot, "notes.txt"), "gizli değil ama sunulmamalı");
        using var client = factory.CreateClient();

        var response = await client.GetAsync($"/images/products/{fileName}");

        response.StatusCode.Should().Be(HttpStatusCode.NotFound);
    }

    // ---------- Yardımcılar ----------

    private static string SeedBarcode(int no) => SeedData.Products.Single(p => p.No == no).Barcode;

    private static async Task<PageOf> ListAsync(HttpClient client, string query)
    {
        var response = await client.GetAsync($"{Products}?{query}");
        response.StatusCode.Should().Be(HttpStatusCode.OK, await response.Content.ReadAsStringAsync());
        return (await response.Content.ReadFromJsonAsync<PageOf>())!;
    }

    private static async Task<List<string>> SearchAsync(HttpClient client, string term) =>
        (await ListAsync(client, $"search={Uri.EscapeDataString(term)}&pageSize=100")).Items.Select(i => i.Barcode).ToList();

    private static async Task<ProductItem> GetAsync(HttpClient client, string path)
    {
        var response = await client.GetAsync(path);
        response.StatusCode.Should().Be(HttpStatusCode.OK, await response.Content.ReadAsStringAsync());
        return (await response.Content.ReadFromJsonAsync<ProductItem>())!;
    }

    private Task<int> CustomerIdAsync(string code) =>
        DbAsync(db => db.Customers.Where(c => c.Code == code).Select(c => c.Id).SingleAsync());

    private async Task<T> DbAsync<T>(Func<AppDbContext, Task<T>> query)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await query(scope.ServiceProvider.GetRequiredService<AppDbContext>());
    }

    private sealed record Ref(int Id, string Name);

    private sealed record ProductItem(string Barcode, string Name, Ref Brand, Ref Category, string Price, string PriceSource, string? BasePrice, string? ImageUrl);

    private sealed record PageOf(List<ProductItem> Items, int Page, int PageSize, int TotalCount);

    private sealed record BrandItem(int Id, string Name);

    private sealed record CategoryItem(int Id, string Name, int? ParentId, int SortOrder);
}
