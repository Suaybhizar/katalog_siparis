using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Orders;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using KatalogSiparis.Infrastructure.Persistence.Seed;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>GET /api/v1/orders: görünürlük, sıralama, sayfalama, filtreler ve doğrulama.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class OrderListTests(ApiFactory factory)
{
    private const string Path = "/api/v1/orders";

    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web)
    {
        Converters = { new System.Text.Json.Serialization.JsonStringEnumConverter() },
    };

    [Fact]
    public async Task Without_token_returns_401()
    {
        using var client = factory.CreateClient();
        (await client.GetAsync(Path)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task Each_role_sees_only_its_visible_orders()
    {
        await SeedOrderAsync("C001");
        await SeedOrderAsync("C004");

        foreach (var role in new[] { UserRole.Admin, UserRole.Staff, UserRole.SalesRep, UserRole.Dealer })
        {
            using var client = await factory.CreateClientAsAsync(role);
            var page = await ListAsync(client, "?pageSize=100");

            var expected = await CountInDbAsync(c => role switch
            {
                UserRole.SalesRep => SeedData.SalesRepCustomerCodes.Contains(c),
                UserRole.Dealer => c == SeedData.DealerCustomerCode,
                _ => true,
            });
            page.TotalCount.Should().Be(expected, role.ToString());
            page.TotalCount.Should().BeGreaterThan(0);
            if (role == UserRole.Dealer)
            {
                page.Items.Should().OnlyContain(o => o.CustomerTitle == "Örnek Kozmetik Ltd. Şti.");
            }
        }

        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var adminTotal = (await ListAsync(admin, "?pageSize=1")).TotalCount;
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);
        (await ListAsync(rep, "?pageSize=1")).TotalCount.Should().BeLessThan(adminTotal);
    }

    [Fact]
    public async Task Other_customers_filter_returns_empty_list_for_dealer_and_rep()
    {
        await SeedOrderAsync("C004");
        var c004 = await CustomerIdAsync("C004");

        foreach (var role in new[] { UserRole.Dealer, UserRole.SalesRep })
        {
            using var client = await factory.CreateClientAsAsync(role);
            var page = await ListAsync(client, $"?customerId={c004}");
            page.Items.Should().BeEmpty();
            page.TotalCount.Should().Be(0);
        }
    }

    [Fact]
    public async Task Orders_are_sorted_newest_first_and_paged()
    {
        for (var i = 0; i < 3; i++)
        {
            await SeedOrderAsync("C003");
        }
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var all = await ListAsync(admin, "?pageSize=100");
        all.Items.Should().BeInDescendingOrder(o => o.CreatedAt);
        all.Items.Select(o => o.Id).Should().OnlyHaveUniqueItems();

        var second = await ListAsync(admin, "?page=2&pageSize=2");
        second.Page.Should().Be(2);
        second.PageSize.Should().Be(2);
        second.TotalCount.Should().Be(all.TotalCount);
        second.Items.Select(o => o.Id).Should().Equal(all.Items.Skip(2).Take(2).Select(o => o.Id));
    }

    [Fact]
    public async Task Status_and_customer_filters_work()
    {
        var id = await SeedOrderAsync("C003", OrderStatus.Approved);
        var c003 = await CustomerIdAsync("C003");
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var byStatus = await ListAsync(admin, "?status=Approved&pageSize=100");
        byStatus.Items.Should().OnlyContain(o => o.Status == OrderStatus.Approved).And.Contain(o => o.Id == id);

        var byCustomer = await ListAsync(admin, $"?customerId={c003}&status=Approved&pageSize=100");
        byCustomer.Items.Should().OnlyContain(o => o.CustomerId == c003 && o.Status == OrderStatus.Approved);
        byCustomer.Items.Should().Contain(o => o.Id == id);
    }

    [Fact]
    public async Task Summary_matches_detail()
    {
        var id = await SeedOrderAsync("C001");
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var raw = await (await admin.GetAsync($"{Path}?pageSize=100")).Content.ReadAsStringAsync();
        using var json = JsonDocument.Parse(raw);
        var item = json.RootElement.GetProperty("items").EnumerateArray().First(e => e.GetProperty("id").GetInt32() == id);
        item.GetProperty("grandTotal").ValueKind.Should().Be(JsonValueKind.String);

        var detail = await admin.GetFromJsonAsync<OrderDto>($"{Path}/{id}", JsonOptions);
        var summary = JsonSerializer.Deserialize<OrderSummaryDto>(item.GetRawText(), JsonOptions)!;
        summary.GrandTotal.Should().Be(detail!.GrandTotal);
        summary.OrderNumber.Should().Be(detail.OrderNumber);
        summary.LineCount.Should().Be(1);
        summary.TotalQuantity.Should().Be(3);
        item.GetProperty("grandTotal").GetString().Should().Be(detail.GrandTotal.ToString("0.00", System.Globalization.CultureInfo.InvariantCulture));
    }

    [Theory]
    [InlineData("?page=0")]
    [InlineData("?page=2147483647&pageSize=100")]
    [InlineData("?pageSize=0")]
    [InlineData("?pageSize=101")]
    [InlineData("?status=Foo")]
    [InlineData("?status=1")]
    public async Task Invalid_query_returns_400(string query)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        (await admin.GetAsync(Path + query)).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    private static async Task<PagedResult<OrderSummaryDto>> ListAsync(HttpClient client, string query)
    {
        var response = await client.GetAsync(Path + query);
        response.StatusCode.Should().Be(HttpStatusCode.OK, await response.Content.ReadAsStringAsync());
        return (await response.Content.ReadFromJsonAsync<PagedResult<OrderSummaryDto>>(JsonOptions))!;
    }

    private async Task<int> CountInDbAsync(Func<string, bool> customerCode)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var codes = await db.Orders.Select(o => db.Customers.Where(c => c.Id == o.CustomerId).Select(c => c.Code).First())
            .ToListAsync();
        return codes.Count(customerCode);
    }

    private async Task<int> CustomerIdAsync(string code)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        return await db.Customers.Where(c => c.Code == code).Select(c => c.Id).SingleAsync();
    }

    private async Task<int> SeedOrderAsync(string customerCode, OrderStatus status = OrderStatus.Submitted)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var userId = await db.Users.Where(u => u.Role == UserRole.Admin).Select(u => u.Id).FirstAsync();
        var customerId = await db.Customers.Where(c => c.Code == customerCode).Select(c => c.Id).SingleAsync();
        var product = await db.Products.OrderBy(p => p.Id).FirstAsync();
        var amounts = KatalogSiparis.Domain.Pricing.LineAmounts.Calculate(product.BasePrice, 3, product.VatRate, 0m);

        var order = new Order
        {
            OrderNumber = "SP-L" + Guid.NewGuid().ToString("N")[..16],
            CustomerId = customerId,
            CreatedByUserId = userId,
            Status = status,
            SubmittedAt = DateTime.UtcNow,
            SubtotalExVat = amounts.NetExVat,
            VatTotal = amounts.Vat,
            GrandTotal = amounts.Total,
        };
        order.Items.Add(new OrderItem
        {
            ProductId = product.Id,
            Barcode = product.Barcode,
            ProductName = product.Name,
            Quantity = 3,
            UnitPriceExVat = product.BasePrice,
            VatRate = product.VatRate,
            LineDiscount = amounts.Discount,
            LineTotalExVat = amounts.NetExVat,
            LineVat = amounts.Vat,
        });
        order.StatusHistory.Add(new OrderStatusHistory
        {
            FromStatus = null,
            ToStatus = status,
            ChangedByUserId = userId,
            ChangedAt = DateTime.UtcNow,
        });
        db.Orders.Add(order);
        await db.SaveChangesAsync();
        return order.Id;
    }
}
