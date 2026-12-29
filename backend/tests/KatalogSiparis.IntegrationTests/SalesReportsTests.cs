using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using KatalogSiparis.Application.Reports;
using KatalogSiparis.Domain.Common;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>GET /api/v1/reports/customer-sales ve top-products: yetki, doğrulama, sıralama, toplamlar, iptal ve silinmiş kayıtlar.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class SalesReportsTests(ApiFactory factory)
{
    private const string CustomerPath = "/api/v1/reports/customer-sales";
    private const string ProductPath = "/api/v1/reports/top-products";
    private const string SummaryPath = "/api/v1/reports/order-summary";

    private static readonly JsonSerializerOptions JsonOptions =
        new(JsonSerializerDefaults.Web) { Converters = { new JsonStringEnumConverter() } };

    /// <summary>Her test için uzak, rastgele bir gün; aralık ReportsTests'inkiyle (2060–2142) çakışmaz.</summary>
    private readonly DateOnly _day = new DateOnly(2200, 1, 1).AddDays(Random.Shared.Next(0, 30000));

    /// <summary>Günün Istanbul 00:00 anı (UTC).</summary>
    private DateTime DayStartUtc => _day.ToDateTime(TimeOnly.MinValue, DateTimeKind.Utc).AddHours(-3);

    private DateTime Noon => DayStartUtc.AddHours(12);

    private string Range => $"?from={_day:yyyy-MM-dd}&to={_day:yyyy-MM-dd}";

    [Theory]
    [InlineData(CustomerPath)]
    [InlineData(ProductPath)]
    public async Task Without_token_returns_401(string path)
    {
        using var client = factory.CreateClient();
        (await client.GetAsync(path + Range)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Theory]
    [InlineData(CustomerPath, UserRole.SalesRep)]
    [InlineData(CustomerPath, UserRole.Dealer)]
    [InlineData(ProductPath, UserRole.SalesRep)]
    [InlineData(ProductPath, UserRole.Dealer)]
    public async Task Rep_and_dealer_get_403(string path, UserRole role)
    {
        using var client = await factory.CreateClientAsAsync(role);
        (await client.GetAsync(path + Range)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    [Theory]
    [InlineData(CustomerPath, UserRole.Admin)]
    [InlineData(CustomerPath, UserRole.Staff)]
    [InlineData(ProductPath, UserRole.Admin)]
    [InlineData(ProductPath, UserRole.Staff)]
    public async Task Admin_and_staff_get_200(string path, UserRole role)
    {
        using var client = await factory.CreateClientAsAsync(role);
        (await client.GetAsync(path + Range)).StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Theory]
    [InlineData(CustomerPath, "", "from")]
    [InlineData(CustomerPath, "?from=2026-12-01", "to")]
    [InlineData(CustomerPath, "?to=2026-12-01", "from")]
    [InlineData(CustomerPath, "?from=2026-12-05&to=2026-12-04", "to")]
    [InlineData(CustomerPath, "?from=2026-01-01&to=2027-01-02", "to")]
    [InlineData(CustomerPath, "?from=2026-12-01&to=2026-12-02&limit=0", "limit")]
    [InlineData(CustomerPath, "?from=2026-12-01&to=2026-12-02&limit=101", "limit")]
    [InlineData(ProductPath, "", "from")]
    [InlineData(ProductPath, "?from=2026-12-01", "to")]
    [InlineData(ProductPath, "?to=2026-12-01", "from")]
    [InlineData(ProductPath, "?from=2026-12-05&to=2026-12-04", "to")]
    [InlineData(ProductPath, "?from=2026-01-01&to=2027-01-02", "to")]
    [InlineData(ProductPath, "?from=2026-12-01&to=2026-12-02&limit=0", "limit")]
    [InlineData(ProductPath, "?from=2026-12-01&to=2026-12-02&limit=101", "limit")]
    [InlineData(ProductPath, "?from=2026-12-01&to=2026-12-02&sort=price", "sort")]
    public async Task Invalid_query_returns_400(string path, string query, string field)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var response = await admin.GetAsync(path + query);
        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        using var json = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
        json.RootElement.GetProperty("errors").TryGetProperty(field, out _).Should().BeTrue();
    }

    [Fact]
    public async Task Customers_are_ranked_by_grand_total_and_limit_keeps_range_totals()
    {
        var customers = await SeedCustomersAsync(2);
        var product = (await SeedProductsAsync(1))[0];
        await SeedOrderAsync(Noon, customers[0].Id, OrderStatus.Submitted, (product, 1, 20.00m));
        await SeedOrderAsync(Noon, customers[1].Id, OrderStatus.Approved, (product, 1, 50.00m));
        await SeedOrderAsync(Noon, customers[1].Id, OrderStatus.Delivered, (product, 1, 34.46m));

        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var raw = await admin.GetStringAsync(CustomerPath + Range);
        using (var json = JsonDocument.Parse(raw))
        {
            // 84,46 + %20 KDV (10,00 + 6,89) = 101,35; 20,00 + 4,00 = 24,00.
            json.RootElement.GetProperty("totalGrandTotal").GetString().Should().Be("125.35");
            json.RootElement.GetProperty("customers")[0].GetProperty("grandTotal").GetString().Should().Be("101.35");
            json.RootElement.GetProperty("customers")[0].GetProperty("subtotalExVat").GetString().Should().Be("84.46");
        }

        var report = JsonSerializer.Deserialize<CustomerSalesReportDto>(raw, JsonOptions)!;
        var first = new CustomerSalesDto(customers[1].Id, customers[1].Code, customers[1].Title, 2, 84.46m, 101.35m);
        report.From.Should().Be(_day);
        report.To.Should().Be(_day);
        report.Customers.Should().Equal(
            first,
            new CustomerSalesDto(customers[0].Id, customers[0].Code, customers[0].Title, 1, 20.00m, 24.00m));

        var limited = (await admin.GetFromJsonAsync<CustomerSalesReportDto>(CustomerPath + Range + "&limit=1", JsonOptions))!;
        limited.Customers.Should().Equal(first);
        limited.CustomerCount.Should().Be(2);
        limited.TotalOrderCount.Should().Be(3);
        limited.TotalExVat.Should().Be(104.46m);
        limited.TotalGrandTotal.Should().Be(125.35m);
    }

    [Fact]
    public async Task Products_are_ranked_by_amount_or_quantity_and_limit_keeps_range_totals()
    {
        var customer = (await SeedCustomersAsync(1))[0];
        var products = await SeedProductsAsync(2);
        var (expensive, frequent) = (products[0], products[1]);
        await SeedOrderAsync(Noon, customer.Id, OrderStatus.Submitted, (expensive, 1, 300.00m), (frequent, 4, 2.50m));
        await SeedOrderAsync(Noon, customer.Id, OrderStatus.Shipped, (frequent, 6, 2.50m));

        var expensiveRow = new TopProductDto(expensive.Id, expensive.Barcode, expensive.Name, 1, 1, 300.00m);
        var frequentRow = new TopProductDto(frequent.Id, frequent.Barcode, frequent.Name, 2, 10, 25.00m);

        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var raw = await admin.GetStringAsync(ProductPath + Range);
        using (var json = JsonDocument.Parse(raw))
        {
            json.RootElement.GetProperty("totalExVat").GetString().Should().Be("325.00");
            json.RootElement.GetProperty("products")[0].GetProperty("totalExVat").GetString().Should().Be("300.00");
        }
        JsonSerializer.Deserialize<TopProductsReportDto>(raw, JsonOptions)!
            .Products.Should().Equal(expensiveRow, frequentRow);

        var byAmount = (await admin.GetFromJsonAsync<TopProductsReportDto>(ProductPath + Range + "&sort=amount", JsonOptions))!;
        byAmount.Products.Should().Equal(expensiveRow, frequentRow);

        var byQuantity = (await admin.GetFromJsonAsync<TopProductsReportDto>(ProductPath + Range + "&sort=quantity", JsonOptions))!;
        byQuantity.Products.Should().Equal(frequentRow, expensiveRow);

        var limited = (await admin.GetFromJsonAsync<TopProductsReportDto>(ProductPath + Range + "&limit=1", JsonOptions))!;
        limited.Products.Should().Equal(expensiveRow);
        limited.ProductCount.Should().Be(2);
        limited.TotalQuantity.Should().Be(11);
        limited.TotalExVat.Should().Be(325.00m);
    }

    [Fact]
    public async Task Cancelled_orders_are_excluded_and_days_follow_istanbul()
    {
        var customers = await SeedCustomersAsync(2);
        var products = await SeedProductsAsync(2);
        // İçeride: Istanbul 00:00 (önceki gün 21:00 UTC) ve 23:59.
        await SeedOrderAsync(DayStartUtc, customers[0].Id, OrderStatus.Submitted, (products[0], 1, 10.00m));
        await SeedOrderAsync(DayStartUtc.AddHours(24).AddMinutes(-1), customers[0].Id, OrderStatus.Submitted, (products[0], 2, 10.00m));
        // Dışarıda: önceki gün 20:59 UTC ve ertesi günün Istanbul 00:00'ı.
        await SeedOrderAsync(DayStartUtc.AddMinutes(-1), customers[1].Id, OrderStatus.Submitted, (products[1], 1, 500.00m));
        await SeedOrderAsync(DayStartUtc.AddHours(24), customers[1].Id, OrderStatus.Submitted, (products[1], 1, 500.00m));
        await SeedOrderAsync(Noon, customers[1].Id, OrderStatus.Cancelled, (products[1], 1, 999.00m));

        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var sales = (await admin.GetFromJsonAsync<CustomerSalesReportDto>(CustomerPath + Range, JsonOptions))!;
        sales.Customers.Should().Equal(
            new CustomerSalesDto(customers[0].Id, customers[0].Code, customers[0].Title, 2, 30.00m, 36.00m));
        sales.CustomerCount.Should().Be(1);
        sales.TotalOrderCount.Should().Be(2);
        sales.TotalGrandTotal.Should().Be(36.00m);

        var top = (await admin.GetFromJsonAsync<TopProductsReportDto>(ProductPath + Range, JsonOptions))!;
        top.Products.Should().Equal(
            new TopProductDto(products[0].Id, products[0].Barcode, products[0].Name, 2, 3, 30.00m));
        top.ProductCount.Should().Be(1);
        top.TotalExVat.Should().Be(30.00m);
    }

    [Fact]
    public async Task Deleted_records_stay_in_reports_without_personal_data_and_totals_agree()
    {
        var customer = (await SeedCustomersAsync(1))[0];
        var product = (await SeedProductsAsync(1))[0];
        var deletedCustomer = await SeedDeletableCustomerAsync();
        var deletedProduct = await SeedDeletableProductAsync();
        await SeedOrderAsync(Noon, deletedCustomer.Id, OrderStatus.Delivered, (deletedProduct, 3, 33.33m), (product, 1, 0.07m));
        await SeedOrderAsync(Noon, customer.Id, OrderStatus.Submitted, (product, 2, 12.34m));
        await SeedOrderAsync(Noon, customer.Id, OrderStatus.Cancelled, (deletedProduct, 1, 999.00m));
        await SoftDeleteAsync(deletedCustomer.Id, deletedProduct.Id);

        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var salesRaw = await admin.GetStringAsync(CustomerPath + Range);
        var topRaw = await admin.GetStringAsync(ProductPath + Range);
        var sales = JsonSerializer.Deserialize<CustomerSalesReportDto>(salesRaw, JsonOptions)!;
        var top = JsonSerializer.Deserialize<TopProductsReportDto>(topRaw, JsonOptions)!;
        var summary = (await admin.GetFromJsonAsync<OrderSummaryReportDto>(SummaryPath + Range, JsonOptions))!;

        sales.Customers.Should().Contain(c =>
            c.CustomerId == deletedCustomer.Id && c.Code == deletedCustomer.Code && c.Title == deletedCustomer.Title);
        top.Products.Should().Contain(p =>
            p.ProductId == deletedProduct.Id && p.Barcode == deletedProduct.Barcode && p.Name == deletedProduct.Name);

        sales.TotalExVat.Should().Be(124.74m);
        sales.TotalGrandTotal.Should().Be(summary.TotalGrandTotal);
        top.TotalExVat.Should().Be(sales.TotalExVat);

        foreach (var raw in new[] { salesRaw, topRaw })
        {
            foreach (var field in new[] { "phone", "address", "taxNumber", "email" })
            {
                raw.Should().NotContainEquivalentOf($"\"{field}\"");
            }
        }
    }

    private async Task<List<Customer>> SeedCustomersAsync(int count)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        return await db.Customers.AsNoTracking().OrderBy(c => c.Id).Take(count).ToListAsync();
    }

    private async Task<List<Product>> SeedProductsAsync(int count)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        return await db.Products.AsNoTracking().OrderBy(p => p.Id).Take(count).ToListAsync();
    }

    private async Task<Customer> SeedDeletableCustomerAsync()
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var customer = new Customer
        {
            Code = "R" + Guid.NewGuid().ToString("N")[..12],
            Title = "Silinecek Rapor Müşterisi",
            TaxNumber = "1111111111",
            Phone = "05000000000",
            Email = "rapor@example.com",
            Address = "Deneme adresi",
        };
        db.Customers.Add(customer);
        await db.SaveChangesAsync();
        return customer;
    }

    private async Task<Product> SeedDeletableProductAsync()
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var template = await db.Products.AsNoTracking().OrderBy(p => p.Id).FirstAsync();
        var product = new Product
        {
            Barcode = Ean13.WithCheckDigit("29" + Random.Shared.NextInt64(0, 10_000_000_000).ToString("D10", System.Globalization.CultureInfo.InvariantCulture)),
            Name = "Silinecek Rapor Ürünü",
            BrandId = template.BrandId,
            CategoryId = template.CategoryId,
            Unit = "Adet",
            VatRate = 20m,
            BasePrice = 33.33m,
        };
        db.Products.Add(product);
        await db.SaveChangesAsync();
        return product;
    }

    private async Task SoftDeleteAsync(int customerId, int productId)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        db.Customers.Remove(await db.Customers.SingleAsync(c => c.Id == customerId));
        db.Products.Remove(await db.Products.SingleAsync(p => p.Id == productId));
        await db.SaveChangesAsync();
    }

    /// <summary>Siparişi satırlarıyla doğrudan yazar (KDV %20, satır bazında yuvarlama); CreatedAt sonradan istenen ana çekilir.</summary>
    private async Task SeedOrderAsync(
        DateTime createdAtUtc, int customerId, OrderStatus status,
        params (Product Product, int Quantity, decimal UnitPrice)[] lines)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var userId = await db.Users.Where(u => u.Role == UserRole.Admin).Select(u => u.Id).FirstAsync();

        var order = new Order
        {
            OrderNumber = "SP-S" + Guid.NewGuid().ToString("N")[..16],
            CustomerId = customerId,
            CreatedByUserId = userId,
            Status = status,
            SubmittedAt = createdAtUtc,
        };
        foreach (var (product, quantity, unitPrice) in lines)
        {
            var total = quantity * unitPrice;
            order.Items.Add(new OrderItem
            {
                ProductId = product.Id,
                Barcode = product.Barcode,
                ProductName = product.Name,
                Quantity = quantity,
                UnitPriceExVat = unitPrice,
                VatRate = 20m,
                LineTotalExVat = total,
                LineVat = Math.Round(total * 0.20m, 2, MidpointRounding.AwayFromZero),
            });
        }
        order.SubtotalExVat = order.Items.Sum(i => i.LineTotalExVat);
        order.VatTotal = order.Items.Sum(i => i.LineVat);
        order.GrandTotal = order.SubtotalExVat + order.VatTotal;

        db.Orders.Add(order);
        await db.SaveChangesAsync();
        await db.Orders.Where(o => o.Id == order.Id)
            .ExecuteUpdateAsync(s => s.SetProperty(o => o.CreatedAt, createdAtUtc));
    }
}
