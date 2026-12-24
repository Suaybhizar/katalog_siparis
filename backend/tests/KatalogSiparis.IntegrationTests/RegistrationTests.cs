using System.Globalization;
using System.Net;
using System.Net.Http.Json;
using KatalogSiparis.Application.Customers;
using KatalogSiparis.Application.Products;
using KatalogSiparis.Domain.Common;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>Benzersiz anahtarla ekleme: silinmiş kaydı geri getirme ve çakışmada 409 (D-024).</summary>
[Collection(ApiTestGroup.Name)]
public sealed class RegistrationTests(ApiFactory factory)
{
    // ---------- Ürün ----------

    [Fact]
    public async Task Adding_deleted_products_barcode_restores_it_with_new_values()
    {
        var (brandId, categoryId, otherBrandId) = await CatalogIdsAsync();
        var barcode = NewBarcode();
        using var client = factory.CreateClient();

        var created = await PostAsync(client, ApiFactory.ProductsPath, Product(barcode, brandId, categoryId, "Eski Ad", 10m));
        created.StatusCode.Should().Be(HttpStatusCode.Created);
        var id = (await created.Content.ReadFromJsonAsync<RegistrationResponse>())!.Id;
        await SoftDeleteAsync<Product>(id);

        var updated = Product(barcode, otherBrandId, categoryId, "Yeni Ad", 25.50m) with { PackSize = 6, VatRate = 10m, Unit = "Kutu" };
        var response = await PostAsync(client, ApiFactory.ProductsPath, updated);

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        var result = (await response.Content.ReadFromJsonAsync<RegistrationResponse>())!;
        result.Restored.Should().BeTrue();
        result.Id.Should().Be(id, "yeni kayıt açılmamalı, eski kayıt geri gelmeli");

        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var products = await db.Products.IgnoreQueryFilters().Where(p => p.Barcode == barcode).ToListAsync();
        products.Should().ContainSingle();
        var product = products[0];
        product.IsDeleted.Should().BeFalse();
        product.DeletedAt.Should().BeNull();
        product.Name.Should().Be("Yeni Ad");
        product.BrandId.Should().Be(otherBrandId);
        product.BasePrice.Should().Be(25.50m);
        product.VatRate.Should().Be(10m);
        product.PackSize.Should().Be(6);
        product.Unit.Should().Be("Kutu");

        var audit = await db.AuditLogs.SingleAsync(a => a.Entity == nameof(Product) && a.EntityId == id.ToString(CultureInfo.InvariantCulture));
        audit.Action.Should().Be("Geri getirildi");
        audit.OldValues.Should().Contain("Eski Ad");
        audit.NewValues.Should().Contain("Yeni Ad");
    }

    [Fact]
    public async Task Adding_active_products_barcode_returns_409_problem_details()
    {
        var (brandId, categoryId, _) = await CatalogIdsAsync();
        var barcode = NewBarcode();
        using var client = factory.CreateClient();
        (await PostAsync(client, ApiFactory.ProductsPath, Product(barcode, brandId, categoryId, "İlk", 10m)))
            .StatusCode.Should().Be(HttpStatusCode.Created);

        var response = await PostAsync(client, ApiFactory.ProductsPath, Product(barcode, brandId, categoryId, "İkinci", 20m));

        await ShouldBeConflictAsync(response, "Bu barkodla kayıtlı bir ürün zaten var.");
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        (await db.Products.SingleAsync(p => p.Barcode == barcode)).Name.Should().Be("İlk", "aktif ürün değişmemeli");
    }

    [Fact]
    public async Task Concurrent_adds_with_same_new_barcode_create_one_product_and_return_409_for_the_rest()
    {
        var (brandId, categoryId, _) = await CatalogIdsAsync();
        var barcode = NewBarcode();
        using var client = factory.CreateClient();

        var responses = await Task.WhenAll(Enumerable.Range(1, 5).Select(i =>
            PostAsync(client, ApiFactory.ProductsPath, Product(barcode, brandId, categoryId, $"Paralel {i}", 10m))));

        responses.Select(r => r.StatusCode).Should().ContainSingle(s => s == HttpStatusCode.Created);
        responses.Where(r => r.StatusCode != HttpStatusCode.Created)
            .Should().AllSatisfy(r => r.StatusCode.Should().Be(HttpStatusCode.Conflict));
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        (await db.Products.IgnoreQueryFilters().CountAsync(p => p.Barcode == barcode)).Should().Be(1);
    }

    [Fact]
    public async Task Invalid_product_returns_400_with_field_errors()
    {
        using var client = factory.CreateClient();

        var response = await PostAsync(client, ApiFactory.ProductsPath,
            new ProductInput("12AB", "", BrandId: 1, CategoryId: 1, Unit: "Adet", PackSize: 0, VatRate: 20m, BasePrice: -1m));

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        response.Content.Headers.ContentType!.MediaType.Should().Be("application/problem+json");
        var problem = (await response.Content.ReadFromJsonAsync<HttpValidationProblemDetails>())!;
        problem.Errors.Keys.Should().Contain([nameof(ProductInput.Barcode), nameof(ProductInput.Name), nameof(ProductInput.PackSize), nameof(ProductInput.BasePrice)]);
    }

    [Fact]
    public async Task Unknown_brand_returns_400()
    {
        var (_, categoryId, _) = await CatalogIdsAsync();
        using var client = factory.CreateClient();

        var response = await PostAsync(client, ApiFactory.ProductsPath, Product(NewBarcode(), int.MaxValue, categoryId, "Ürün", 1m));

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await response.Content.ReadFromJsonAsync<HttpValidationProblemDetails>())!.Errors.Should().ContainKey(nameof(ProductInput.BrandId));
    }

    // ---------- Müşteri ----------

    [Fact]
    public async Task Adding_deleted_customers_code_restores_it_with_new_values()
    {
        var code = NewCustomerCode();
        using var client = factory.CreateClient();
        var created = await PostAsync(client, ApiFactory.CustomersPath, new CustomerInput(code, "Eski Unvan", City: "Bursa"));
        created.StatusCode.Should().Be(HttpStatusCode.Created);
        var id = (await created.Content.ReadFromJsonAsync<RegistrationResponse>())!.Id;
        await SoftDeleteAsync<Customer>(id);

        var response = await PostAsync(client, ApiFactory.CustomersPath,
            new CustomerInput(code, "Yeni Unvan", TaxNumber: "1234567890", City: "İzmir", Phone: "02321234567"));

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        var result = (await response.Content.ReadFromJsonAsync<RegistrationResponse>())!;
        result.Restored.Should().BeTrue();
        result.Id.Should().Be(id);

        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var customers = await db.Customers.IgnoreQueryFilters().Where(c => c.Code == code).ToListAsync();
        customers.Should().ContainSingle();
        var customer = customers[0];
        customer.IsDeleted.Should().BeFalse();
        customer.DeletedAt.Should().BeNull();
        customer.Title.Should().Be("Yeni Unvan");
        customer.City.Should().Be("İzmir");
        customer.TaxNumber.Should().Be("1234567890");

        var audit = await db.AuditLogs.SingleAsync(a => a.Entity == nameof(Customer) && a.EntityId == id.ToString(CultureInfo.InvariantCulture));
        audit.Action.Should().Be("Geri getirildi");
        audit.NewValues.Should().Contain("Yeni Unvan");
        audit.NewValues.Should().NotContain("1234567890", "denetim kaydına VKN/TCKN yazılmaz");
        audit.NewValues.Should().NotContain("02321234567", "denetim kaydına telefon yazılmaz");
    }

    [Fact]
    public async Task Adding_active_customers_code_returns_409_problem_details()
    {
        var code = NewCustomerCode();
        using var client = factory.CreateClient();
        (await PostAsync(client, ApiFactory.CustomersPath, new CustomerInput(code, "İlk Müşteri")))
            .StatusCode.Should().Be(HttpStatusCode.Created);

        var response = await PostAsync(client, ApiFactory.CustomersPath, new CustomerInput(code, "İkinci Müşteri"));

        await ShouldBeConflictAsync(response, "Bu müşteri koduyla kayıtlı bir müşteri zaten var.");
    }

    [Fact]
    public async Task Seed_customer_code_is_rejected_with_409()
    {
        using var client = factory.CreateClient();

        var response = await PostAsync(client, ApiFactory.CustomersPath, new CustomerInput("C001", "Kopya"));

        await ShouldBeConflictAsync(response, CustomerRegistrationService.DuplicateMessage);
    }

    // ---------- Yardımcılar ----------

    private static Task<HttpResponseMessage> PostAsync<T>(HttpClient client, string path, T body) =>
        client.PostAsJsonAsync(path, body);

    private static async Task ShouldBeConflictAsync(HttpResponseMessage response, string title)
    {
        response.StatusCode.Should().Be(HttpStatusCode.Conflict);
        response.Content.Headers.ContentType!.MediaType.Should().Be("application/problem+json");
        var problem = (await response.Content.ReadFromJsonAsync<ProblemDetails>())!;
        problem.Status.Should().Be(409);
        problem.Title.Should().Be(title);
        problem.Extensions.Should().ContainKey("traceId");
    }

    private static ProductInput Product(string barcode, int brandId, int categoryId, string name, decimal price) =>
        new(barcode, name, brandId, categoryId, Unit: "Adet", PackSize: 12, VatRate: 20m, BasePrice: price);

    private async Task<(int BrandId, int CategoryId, int OtherBrandId)> CatalogIdsAsync()
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var brands = await db.Brands.OrderBy(b => b.Id).Select(b => b.Id).Take(2).ToListAsync();
        var categoryId = await db.Categories.OrderBy(c => c.Id).Select(c => c.Id).FirstAsync();
        return (brands[0], categoryId, brands[1]);
    }

    private async Task SoftDeleteAsync<T>(int id) where T : class
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        db.Remove((await db.Set<T>().FindAsync(id))!);
        await db.SaveChangesAsync();
    }

    // Test barkodları 2 ile başlar (mağaza içi aralık); seed barkodlarıyla (869...) çakışmaz.
    private static string NewBarcode() => Ean13.WithCheckDigit(
        "2" + Random.Shared.NextInt64(0, 100_000_000_000).ToString("D11", CultureInfo.InvariantCulture));

    private static string NewCustomerCode() => "T" + Guid.NewGuid().ToString("N")[..10].ToUpperInvariant();
}
