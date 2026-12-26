using System.Globalization;
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using KatalogSiparis.Application.Orders;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Domain.Pricing;
using KatalogSiparis.Infrastructure.Persistence;
using KatalogSiparis.Infrastructure.Persistence.Seed;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>
/// POST /api/v1/orders: sunucu fiyatı ve toplamları, numara, Gönderildi durumu, idempotency (tekrar, eşzamanlı,
/// başkasının anahtarı), yetki (401/403/404) ve doğrulama (400).
/// </summary>
[Collection(ApiTestGroup.Name)]
public sealed class OrderCreateTests(ApiFactory factory)
{
    private const string Path = "/api/v1/orders";

    private static readonly string SpecialBarcode = SeedData.Products.Single(p => p.No == 1).Barcode;
    private static readonly string ListBarcode = SeedData.Products.Single(p => p.No == 2).Barcode;

    // ---------- Mutlu yol ----------

    [Theory]
    [InlineData(UserRole.Admin)]
    [InlineData(UserRole.SalesRep)]
    public async Task Creates_submitted_order_with_number_location_and_history(UserRole role)
    {
        using var client = await factory.CreateClientAsAsync(role);
        var customerId = await CustomerIdAsync(SeedData.DealerCustomerCode);

        var response = await client.PostAsJsonAsync(Path, Body(customerId, NewKey(), [Line(SpecialBarcode, 2)], "  Acil  "));

        response.StatusCode.Should().Be(HttpStatusCode.Created, await response.Content.ReadAsStringAsync());
        var order = (await response.Content.ReadFromJsonAsync<OrderDto>(JsonOptions))!;
        order.OrderNumber.Should().MatchRegex(@"^SP-\d{4}-\d{6}$").And.EndWith(order.Id.ToString("D6", CultureInfo.InvariantCulture));
        order.Status.Should().Be(OrderStatus.Submitted);
        order.SubmittedAt.Should().NotBeNull();
        order.Note.Should().Be("Acil");
        order.History.Select(h => (h.FromStatus, h.ToStatus)).Should().Equal(
            (null, OrderStatus.Draft), (OrderStatus.Draft, OrderStatus.Submitted));
        order.History.Should().OnlyContain(h => h.ChangedByUserId == SeedUserId(role));
        response.Headers.Location!.AbsolutePath.Should().BeEquivalentTo($"{Path}/{order.Id}");
    }

    [Fact]
    public async Task Dates_read_from_database_are_marked_as_utc()
    {
        // "Z" olmazsa telefon tarihi yerel saat sanır ve 3 saat geri gösterir.
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CustomerIdAsync(SeedData.DealerCustomerCode);
        var created = await admin.PostAsJsonAsync(Path, Body(customerId, NewKey(), [Line(ListBarcode, 1)]));
        created.StatusCode.Should().Be(HttpStatusCode.Created);

        var detail = await admin.GetFromJsonAsync<JsonElement>(created.Headers.Location);
        var list = await admin.GetFromJsonAsync<JsonElement>($"{Path}?page=1&pageSize=1");

        detail.GetProperty("createdAt").GetString().Should().EndWith("Z");
        detail.GetProperty("submittedAt").GetString().Should().EndWith("Z");
        detail.GetProperty("history")[0].GetProperty("changedAt").GetString().Should().EndWith("Z");
        list.GetProperty("items")[0].GetProperty("createdAt").GetString().Should().EndWith("Z");
    }

    [Fact]
    public async Task Prices_come_from_server_and_client_price_fields_are_ignored()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CustomerIdAsync(SeedData.DealerCustomerCode);
        var special = await SpecialPriceAsync(customerId, SpecialBarcode);
        var body = new
        {
            customerId,
            idempotencyKey = NewKey(),
            grandTotal = "1.00",
            subtotalExVat = "1.00",
            items = new object[]
            {
                new { barcode = SpecialBarcode, quantity = 3, unitPrice = "0.01", lineTotalExVat = "0.01" },
                new { barcode = ListBarcode, quantity = 7, unitPrice = "0.01" },
            },
        };

        var response = await admin.PostAsJsonAsync(Path, body);

        response.StatusCode.Should().Be(HttpStatusCode.Created, await response.Content.ReadAsStringAsync());
        var order = (await response.Content.ReadFromJsonAsync<OrderDto>(JsonOptions))!;
        order.Items.Should().HaveCount(2);
        order.Items[0].UnitPriceExVat.Should().Be(special);
        foreach (var item in order.Items)
        {
            var expected = LineAmounts.Calculate(item.UnitPriceExVat, item.Quantity, item.VatRate, 0m);
            item.UnitPriceExVat.Should().BeGreaterThan(0.01m);
            item.LineDiscount.Should().Be(0m);
            item.LineTotalExVat.Should().Be(expected.NetExVat);
            item.LineVat.Should().Be(expected.Vat);
        }
        order.SubtotalExVat.Should().Be(order.Items.Sum(i => i.LineTotalExVat));
        order.VatTotal.Should().Be(order.Items.Sum(i => i.LineVat));
        order.GrandTotal.Should().Be(order.SubtotalExVat + order.VatTotal);

        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var saved = await db.OrderItems.Where(i => i.OrderId == order.Id).OrderBy(i => i.Id).ToListAsync();
        var product = await db.Products.SingleAsync(p => p.Barcode == SpecialBarcode);
        saved[0].ProductId.Should().Be(product.Id);
        saved[0].ProductName.Should().Be(product.Name);
        saved[0].Barcode.Should().Be(SpecialBarcode);
        saved[0].UnitPriceExVat.Should().Be(special);
    }

    [Fact]
    public async Task Admin_can_give_discount_and_line_discount_is_calculated()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CustomerIdAsync("C003");

        var response = await admin.PostAsJsonAsync(Path, Body(customerId, NewKey(), [Line(ListBarcode, 3, 10m)]));

        response.StatusCode.Should().Be(HttpStatusCode.Created, await response.Content.ReadAsStringAsync());
        var item = (await response.Content.ReadFromJsonAsync<OrderDto>(JsonOptions))!.Items.Single();
        var expected = LineAmounts.Calculate(item.UnitPriceExVat, 3, item.VatRate, 10m);
        item.DiscountRate.Should().Be(10m);
        item.LineDiscount.Should().Be(expected.Discount).And.BeGreaterThan(0m);
        item.LineTotalExVat.Should().Be(expected.NetExVat);
        item.LineVat.Should().Be(expected.Vat);
    }

    // ---------- Bayi (D-044) ----------

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task Dealer_creates_submitted_order_for_own_customer_with_own_price(bool sendCustomerId)
    {
        using var dealer = await factory.CreateClientAsAsync(UserRole.Dealer);
        var own = await CustomerIdAsync(SeedData.DealerCustomerCode);
        var special = await SpecialPriceAsync(own, SpecialBarcode);
        var body = new
        {
            customerId = sendCustomerId ? own : (int?)null,
            idempotencyKey = NewKey(),
            items = new[] { Line(SpecialBarcode, 2) },
        };

        var response = await dealer.PostAsJsonAsync(Path, body);

        response.StatusCode.Should().Be(HttpStatusCode.Created, await response.Content.ReadAsStringAsync());
        var order = (await response.Content.ReadFromJsonAsync<OrderDto>(JsonOptions))!;
        order.Status.Should().Be(OrderStatus.Submitted);
        order.CustomerId.Should().Be(own);
        order.Items.Single().UnitPriceExVat.Should().Be(special);
        order.History.Select(h => (h.FromStatus, h.ToStatus)).Should().Equal(
            (null, OrderStatus.Draft), (OrderStatus.Draft, OrderStatus.Submitted));
        order.History.Should().OnlyContain(h => h.ChangedByUserId == SeedUserId(UserRole.Dealer));
    }

    [Fact]
    public async Task Dealer_discount_returns_400_and_creates_nothing()
    {
        using var dealer = await factory.CreateClientAsAsync(UserRole.Dealer);
        var own = await CustomerIdAsync(SeedData.DealerCustomerCode);
        var key = NewKey();

        var errors = await ValidationErrorsAsync(await dealer.PostAsJsonAsync(Path, Body(own, key, [Line(ListBarcode, 1, 5m)])));

        errors.Should().ContainKey("items[0].discountRate").WhoseValue.Should().Contain(OrderCreationService.DealerDiscountMessage);
        (await OrderCountAsync(key)).Should().Be(0);
    }

    [Fact]
    public async Task Dealer_same_key_returns_existing_order_with_200()
    {
        using var dealer = await factory.CreateClientAsAsync(UserRole.Dealer);
        var own = await CustomerIdAsync(SeedData.DealerCustomerCode);
        var key = NewKey();

        var first = await dealer.PostAsJsonAsync(Path, Body(own, key, [Line(ListBarcode, 1)]));
        var second = await dealer.PostAsJsonAsync(Path, Body(own, key, [Line(ListBarcode, 1)]));

        first.StatusCode.Should().Be(HttpStatusCode.Created, await first.Content.ReadAsStringAsync());
        second.StatusCode.Should().Be(HttpStatusCode.OK, await second.Content.ReadAsStringAsync());
        var a = (await first.Content.ReadFromJsonAsync<OrderDto>(JsonOptions))!;
        var b = (await second.Content.ReadFromJsonAsync<OrderDto>(JsonOptions))!;
        b.Id.Should().Be(a.Id);
        (await OrderCountAsync(key)).Should().Be(1);
    }

    // ---------- Idempotency ----------

    [Fact]
    public async Task Same_key_returns_existing_order_with_200()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CustomerIdAsync("C003");
        var key = NewKey();

        var first = await admin.PostAsJsonAsync(Path, Body(customerId, key, [Line(ListBarcode, 1)]));
        var second = await admin.PostAsJsonAsync(Path, Body(customerId, key, [Line(ListBarcode, 5)]));

        first.StatusCode.Should().Be(HttpStatusCode.Created);
        second.StatusCode.Should().Be(HttpStatusCode.OK);
        var a = (await first.Content.ReadFromJsonAsync<OrderDto>(JsonOptions))!;
        var b = (await second.Content.ReadFromJsonAsync<OrderDto>(JsonOptions))!;
        b.Id.Should().Be(a.Id);
        b.Items.Single().Quantity.Should().Be(1);
        (await OrderCountAsync(key)).Should().Be(1);
    }

    [Fact]
    public async Task Concurrent_requests_with_same_key_create_one_order()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CustomerIdAsync("C003");
        var key = NewKey();

        var responses = await Task.WhenAll(Enumerable.Range(0, 2)
            .Select(_ => admin.PostAsJsonAsync(Path, Body(customerId, key, [Line(ListBarcode, 2)]))));

        responses.Select(r => r.StatusCode).Should().BeEquivalentTo([HttpStatusCode.Created, HttpStatusCode.OK]);
        var ids = await Task.WhenAll(responses.Select(async r => (await r.Content.ReadFromJsonAsync<OrderDto>(JsonOptions))!.Id));
        ids.Distinct().Should().ContainSingle();
        (await OrderCountAsync(key)).Should().Be(1);
    }

    [Fact]
    public async Task Key_of_another_user_returns_409()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        using var staff = await factory.CreateClientAsAsync(UserRole.Staff);
        var customerId = await CustomerIdAsync("C003");
        var key = NewKey();
        (await admin.PostAsJsonAsync(Path, Body(customerId, key, [Line(ListBarcode, 1)])))
            .StatusCode.Should().Be(HttpStatusCode.Created);

        await ShouldBeProblemAsync(
            await staff.PostAsJsonAsync(Path, Body(customerId, key, [Line(ListBarcode, 1)])),
            HttpStatusCode.Conflict, OrderCreationService.KeyConflictMessage);
        (await OrderCountAsync(key)).Should().Be(1);
    }

    // ---------- 401 / 403 / 404 ----------

    [Fact]
    public async Task Without_token_returns_401()
    {
        using var client = factory.CreateClient();
        var customerId = await CustomerIdAsync("C003");

        (await client.PostAsJsonAsync(Path, Body(customerId, NewKey(), [Line(ListBarcode, 1)])))
            .StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task Dealer_cannot_create_order_for_another_or_unknown_customer()
    {
        using var dealer = await factory.CreateClientAsAsync(UserRole.Dealer);
        var other = await CustomerIdAsync("C004");

        // Var olan ve olmayan müşteri aynı yanıtı alır (varlığı sızmaz).
        foreach (var customerId in new[] { other, 999_999 })
        {
            var key = NewKey();
            await ShouldBeProblemAsync(
                await dealer.PostAsJsonAsync(Path, Body(customerId, key, [Line(ListBarcode, 1)])),
                HttpStatusCode.Forbidden, OrderCreationService.DealerCustomerMessage);
            (await OrderCountAsync(key)).Should().Be(0);
        }
    }

    [Fact]
    public async Task Sales_rep_unassigned_customer_and_unknown_customer_return_404()
    {
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var unassigned = await CustomerIdAsync("C004");

        await ShouldBeProblemAsync(
            await rep.PostAsJsonAsync(Path, Body(unassigned, NewKey(), [Line(ListBarcode, 1)])),
            HttpStatusCode.NotFound, OrderCreationService.CustomerNotFoundMessage);
        await ShouldBeProblemAsync(
            await admin.PostAsJsonAsync(Path, Body(999_999, NewKey(), [Line(ListBarcode, 1)])),
            HttpStatusCode.NotFound, OrderCreationService.CustomerNotFoundMessage);
    }

    // ---------- 400 ----------

    [Fact]
    public async Task Inactive_customer_returns_400()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CreateInactiveCustomerAsync();

        var errors = await ValidationErrorsAsync(await admin.PostAsJsonAsync(Path, Body(customerId, NewKey(), [Line(ListBarcode, 1)])));

        errors.Should().ContainKey("customerId").WhoseValue.Should().Contain(OrderCreationService.InactiveCustomerMessage);
    }

    [Fact]
    public async Task Unknown_or_inactive_barcode_returns_400_with_item_field()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CustomerIdAsync("C003");
        var inactive = await CreateInactiveProductAsync();
        var key = NewKey();

        var errors = await ValidationErrorsAsync(await admin.PostAsJsonAsync(Path,
            Body(customerId, key, [Line(ListBarcode, 1), Line("8690000099999", 1), Line(inactive, 1)])));

        errors.Should().ContainKey("items[1].barcode").WhoseValue.Single().Should().Contain("8690000099999");
        errors.Should().ContainKey("items[2].barcode").WhoseValue.Single().Should().Contain(inactive);
        errors.Should().NotContainKey("items[0].barcode");
        (await OrderCountAsync(key)).Should().Be(0);
    }

    [Fact]
    public async Task Invalid_items_return_400()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CustomerIdAsync("C003");

        (await ValidationErrorsAsync(await admin.PostAsJsonAsync(Path, Body(customerId, NewKey(), []))))
            .Should().ContainKey("Items");
        (await ValidationErrorsAsync(await admin.PostAsJsonAsync(Path,
            Body(customerId, NewKey(), [Line(ListBarcode, 1), Line(ListBarcode, 2)])))).Should().ContainKey("Items");
        (await ValidationErrorsAsync(await admin.PostAsJsonAsync(Path, Body(customerId, NewKey(), [Line(ListBarcode, 0)]))))
            .Should().ContainKey("Items[0].Quantity");
        (await ValidationErrorsAsync(await admin.PostAsJsonAsync(Path, Body(customerId, "kisa", [Line(ListBarcode, 1)]))))
            .Should().ContainKey("IdempotencyKey");
    }

    [Fact]
    public async Task Sales_rep_discount_above_limit_returns_400()
    {
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);
        var customerId = await CustomerIdAsync(SeedData.DealerCustomerCode);
        var key = NewKey();

        var errors = await ValidationErrorsAsync(await rep.PostAsJsonAsync(Path, Body(customerId, key, [Line(ListBarcode, 1, 5m)])));

        errors.Should().ContainKey("items[0].discountRate").WhoseValue.Should().Contain("İskonto oranı en fazla %0 olabilir.");
        (await OrderCountAsync(key)).Should().Be(0);
    }

    // ---------- Beklenen toplam (D-051) ----------

    [Fact]
    public async Task Matching_expected_total_creates_order()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CustomerIdAsync("C003");
        var reference = await admin.PostAsJsonAsync(Path, Body(customerId, NewKey(), [Line(ListBarcode, 3)]));
        var total = (await reference.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("grandTotal").GetString();

        var response = await admin.PostAsJsonAsync(Path, ExpectedBody(customerId, NewKey(), 3, total!));

        response.StatusCode.Should().Be(HttpStatusCode.Created, await response.Content.ReadAsStringAsync());
    }

    [Fact]
    public async Task Different_expected_total_is_rejected_with_current_total_and_no_order()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CustomerIdAsync("C003");
        var reference = await admin.PostAsJsonAsync(Path, Body(customerId, NewKey(), [Line(ListBarcode, 3)]));
        var total = (await reference.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("grandTotal").GetString();
        var key = NewKey();

        var response = await admin.PostAsJsonAsync(Path, ExpectedBody(customerId, key, 3, "0.01"));

        response.StatusCode.Should().Be(HttpStatusCode.Conflict, await response.Content.ReadAsStringAsync());
        var problem = await response.Content.ReadFromJsonAsync<JsonElement>();
        problem.GetProperty("code").GetString().Should().Be("price-changed");
        problem.GetProperty("currentGrandTotal").GetString().Should().Be(total);
        (await OrderCountAsync(key)).Should().Be(0);

        // Kullanıcı yeni toplamı onaylayınca aynı anahtar kullanılabilir.
        (await admin.PostAsJsonAsync(Path, ExpectedBody(customerId, key, 3, total!))).StatusCode.Should().Be(HttpStatusCode.Created);
        (await OrderCountAsync(key)).Should().Be(1);
    }

    [Fact]
    public async Task Existing_order_is_returned_even_if_expected_total_no_longer_matches()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CustomerIdAsync("C003");
        var key = NewKey();
        (await admin.PostAsJsonAsync(Path, Body(customerId, key, [Line(ListBarcode, 1)]))).StatusCode.Should().Be(HttpStatusCode.Created);

        // İlk yanıt telefona ulaşmamış, bu arada fiyat değişmiş gibi.
        var retry = await admin.PostAsJsonAsync(Path, ExpectedBody(customerId, key, 1, "0.01"));

        retry.StatusCode.Should().Be(HttpStatusCode.OK, await retry.Content.ReadAsStringAsync());
        (await OrderCountAsync(key)).Should().Be(1);
    }

    private static object ExpectedBody(int customerId, string key, int quantity, string expectedGrandTotal) =>
        new { customerId, idempotencyKey = key, items = new[] { Line(ListBarcode, quantity) }, expectedGrandTotal };

    // ---------- Yardımcılar ----------

    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web)
    {
        Converters = { new System.Text.Json.Serialization.JsonStringEnumConverter() },
    };

    private static string NewKey() => "test-" + Guid.NewGuid().ToString("N");

    private static object Line(string barcode, int quantity, decimal? discountRate = null) =>
        new { barcode, quantity, discountRate };

    private static object Body(int customerId, string key, object[] items, string? note = null) =>
        new { customerId, idempotencyKey = key, items, note };

    private static async Task ShouldBeProblemAsync(HttpResponseMessage response, HttpStatusCode status, string title)
    {
        response.StatusCode.Should().Be(status, await response.Content.ReadAsStringAsync());
        (await response.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be(title);
    }

    private static async Task<IDictionary<string, string[]>> ValidationErrorsAsync(HttpResponseMessage response)
    {
        response.StatusCode.Should().Be(HttpStatusCode.BadRequest, await response.Content.ReadAsStringAsync());
        return (await response.Content.ReadFromJsonAsync<ValidationProblemDetails>())!.Errors;
    }

    private int SeedUserId(UserRole role)
    {
        using var scope = factory.Services.CreateScope();
        var email = TestAuth.SeedEmail(role);
        return scope.ServiceProvider.GetRequiredService<AppDbContext>().Users.Where(u => u.Email == email).Select(u => u.Id).Single();
    }

    private async Task<int> CustomerIdAsync(string code)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        return await db.Customers.Where(c => c.Code == code).Select(c => c.Id).SingleAsync();
    }

    private async Task<decimal> SpecialPriceAsync(int customerId, string barcode)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        return await db.CustomerProductPrices
            .Where(x => x.CustomerId == customerId && x.Product!.Barcode == barcode)
            .Select(x => x.Price)
            .SingleAsync();
    }

    private async Task<int> OrderCountAsync(string key)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        return await db.Orders.IgnoreQueryFilters().CountAsync(o => o.IdempotencyKey == key);
    }

    private async Task<int> CreateInactiveCustomerAsync()
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var customer = new Customer
        {
            Code = "P" + Guid.NewGuid().ToString("N")[..8].ToUpperInvariant(),
            Title = "Pasif Müşteri Testi",
            IsActive = false,
        };
        db.Customers.Add(customer);
        await db.SaveChangesAsync();
        return customer.Id;
    }

    private async Task<string> CreateInactiveProductAsync()
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var template = await db.Products.OrderBy(p => p.Id).FirstAsync();
        var product = new Product
        {
            Barcode = "8696" + Random.Shared.NextInt64(100_000_000, 999_999_999).ToString(CultureInfo.InvariantCulture),
            Name = "Pasif Sipariş Ürünü",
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
    }
}
