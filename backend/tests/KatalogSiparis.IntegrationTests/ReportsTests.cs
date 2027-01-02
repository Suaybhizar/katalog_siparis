using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using KatalogSiparis.Application.Reports;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>GET /api/v1/reports/order-summary: yetki, doğrulama, Istanbul günü gruplaması, durum dağılımı, iptal toplam dışı.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class ReportsTests(ApiFactory factory)
{
    private const string Path = "/api/v1/reports/order-summary";

    private static readonly JsonSerializerOptions JsonOptions =
        new(JsonSerializerDefaults.Web) { Converters = { new JsonStringEnumConverter() } };

    /// <summary>Ortak test veritabanındaki diğer siparişlerle karışmasın diye her test için uzak, rastgele bir gün.</summary>
    private readonly DateOnly Day1 = new DateOnly(2060, 1, 1).AddDays(Random.Shared.Next(0, 30000));

    [Fact]
    public async Task Without_token_returns_401()
    {
        using var client = factory.CreateClient();
        (await client.GetAsync($"{Path}?from=2026-12-01&to=2026-12-02")).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Theory]
    [InlineData(UserRole.SalesRep)]
    [InlineData(UserRole.Dealer)]
    public async Task Rep_and_dealer_get_403(UserRole role)
    {
        using var client = await factory.CreateClientAsAsync(role);
        (await client.GetAsync($"{Path}?from=2026-12-01&to=2026-12-02")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    [Theory]
    [InlineData("")]
    [InlineData("?from=2026-12-01")]
    [InlineData("?to=2026-12-01")]
    [InlineData("?from=2026-12-05&to=2026-12-04")]
    [InlineData("?from=2026-01-01&to=2027-01-02")]
    [InlineData("?from=foo&to=2026-12-01")]
    [InlineData("?from=9999-12-30&to=9999-12-31")]
    [InlineData("?from=0001-01-01&to=0001-01-02")]
    public async Task Invalid_query_returns_400(string query)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var response = await admin.GetAsync(Path + query);
        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await response.Content.ReadAsStringAsync()).Should().Contain("\"errors\"");
    }

    [Theory]
    [InlineData(UserRole.Admin)]
    [InlineData(UserRole.Staff)]
    public async Task Groups_by_istanbul_day_and_shows_cancelled_only_in_status_split(UserRole role)
    {
        var day2 = Day1.AddDays(1);
        var day1StartUtc = Day1.ToDateTime(TimeOnly.MinValue, DateTimeKind.Utc).AddHours(-3);
        // Day1 00:30 ve 23:30 Istanbul; ikincisi UTC'de hâlâ Day1 ama üçüncüsü (Day2 00:10) UTC'de Day1 21:10.
        await SeedOrderAsync(day1StartUtc.AddMinutes(30), 100.10m, OrderStatus.Submitted);
        await SeedOrderAsync(day1StartUtc.AddHours(23).AddMinutes(30), 20.00m, OrderStatus.Delivered);
        await SeedOrderAsync(day1StartUtc.AddHours(24).AddMinutes(10), 5.25m, OrderStatus.Approved);
        await SeedOrderAsync(day1StartUtc.AddHours(2), 999m, OrderStatus.Cancelled);
        await SeedOrderAsync(day1StartUtc.AddMinutes(-1), 7m, OrderStatus.Submitted); // önceki gün, aralık dışı

        using var client = await factory.CreateClientAsAsync(role);
        var response = await client.GetAsync($"{Path}?from={Day1:yyyy-MM-dd}&to={day2:yyyy-MM-dd}");
        response.StatusCode.Should().Be(HttpStatusCode.OK, await response.Content.ReadAsStringAsync());

        var raw = await response.Content.ReadAsStringAsync();
        using (var json = JsonDocument.Parse(raw))
        {
            json.RootElement.GetProperty("totalGrandTotal").GetString().Should().Be("125.35");
            json.RootElement.GetProperty("byStatus")[0].GetProperty("status").GetString().Should().Be("Submitted");
            json.RootElement.GetProperty("days")[0].GetProperty("date").GetString().Should().Be($"{Day1:yyyy-MM-dd}");
        }

        var report = (await response.Content.ReadFromJsonAsync<OrderSummaryReportDto>(JsonOptions))!;
        report.From.Should().Be(Day1);
        report.To.Should().Be(day2);
        report.Days.Should().Equal(
            new DailyOrderTotalDto(Day1, 2, 120.10m),
            new DailyOrderTotalDto(day2, 1, 5.25m));
        report.TotalOrderCount.Should().Be(3);
        report.TotalGrandTotal.Should().Be(125.35m);
        // İki gün farklı aylara düşebilir.
        var month1 = new DateOnly(Day1.Year, Day1.Month, 1);
        var month2 = new DateOnly(day2.Year, day2.Month, 1);
        report.Months.Should().Equal(month1 == month2
            ? [new MonthlyOrderTotalDto(month1, 3, 125.35m)]
            : new MonthlyOrderTotalDto[] { new(month1, 2, 120.10m), new(month2, 1, 5.25m) });
        report.ByStatus.Should().Equal(
            new StatusOrderTotalDto(OrderStatus.Submitted, 1, 100.10m),
            new StatusOrderTotalDto(OrderStatus.Approved, 1, 5.25m),
            new StatusOrderTotalDto(OrderStatus.Delivered, 1, 20.00m),
            new StatusOrderTotalDto(OrderStatus.Cancelled, 1, 999m));
    }

    /// <summary>Raporu doğrudan veritabanına yazılan siparişle dener; CreatedAt kayıttan sonra istenen ana çekilir.</summary>
    private async Task SeedOrderAsync(DateTime createdAtUtc, decimal grandTotal, OrderStatus status)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var userId = await db.Users.Where(u => u.Role == UserRole.Admin).Select(u => u.Id).FirstAsync();
        var customerId = await db.Customers.OrderBy(c => c.Id).Select(c => c.Id).FirstAsync();

        var order = new Order
        {
            OrderNumber = "SP-R" + Guid.NewGuid().ToString("N")[..16],
            CustomerId = customerId,
            CreatedByUserId = userId,
            Status = status,
            SubmittedAt = createdAtUtc,
            SubtotalExVat = grandTotal,
            VatTotal = 0m,
            GrandTotal = grandTotal,
        };
        db.Orders.Add(order);
        await db.SaveChangesAsync();
        await db.Orders.Where(o => o.Id == order.Id)
            .ExecuteUpdateAsync(s => s.SetProperty(o => o.CreatedAt, createdAtUtc));
    }
}
