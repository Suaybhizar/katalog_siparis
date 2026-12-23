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
/// /api/v1/orders/{id} ve /status: durum makinesi (409), rol/sahiplik yetkisi (403), görünürlük (404),
/// doğrulama (400) ve geçmiş kaydı. Siparişler doğrudan veritabanına yazılır (oluşturma ucu sonraki parçada).
/// </summary>
[Collection(ApiTestGroup.Name)]
public sealed class OrderStatusTests(ApiFactory factory)
{
    private const string Path = "/api/v1/orders";
    private const string Forbidden = "Bu işlem için yetkiniz yok.";

    // ---------- 401 / 404 ----------

    [Fact]
    public async Task Without_token_returns_401()
    {
        using var client = factory.CreateClient();
        var id = await CreateOrderAsync(SeedData.DealerCustomerCode, UserRole.Admin);

        (await client.GetAsync($"{Path}/{id}")).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await client.PostAsJsonAsync($"{Path}/{id}/status", Body(OrderStatus.Submitted)))
            .StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task Unknown_order_returns_404()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        await ShouldBeProblemAsync(await admin.GetAsync($"{Path}/999999"), HttpStatusCode.NotFound, OrderService.NotFoundMessage);
        await ShouldBeProblemAsync(
            await admin.PostAsJsonAsync($"{Path}/999999/status", Body(OrderStatus.Submitted)),
            HttpStatusCode.NotFound, OrderService.NotFoundMessage);
    }

    [Fact]
    public async Task Dealer_and_sales_rep_cannot_see_other_customers_orders()
    {
        // C004: bayinin de temsilcinin de müşterisi değil.
        var id = await CreateOrderAsync("C004", UserRole.Admin);
        foreach (var role in new[] { UserRole.Dealer, UserRole.SalesRep })
        {
            using var client = await factory.CreateClientAsAsync(role);
            await ShouldBeProblemAsync(await client.GetAsync($"{Path}/{id}"), HttpStatusCode.NotFound, OrderService.NotFoundMessage);
            await ShouldBeProblemAsync(
                await client.PostAsJsonAsync($"{Path}/{id}/status", Body(OrderStatus.Cancelled)),
                HttpStatusCode.NotFound, OrderService.NotFoundMessage);
        }
        (await StatusInDbAsync(id)).Should().Be(OrderStatus.Draft);
    }

    // ---------- Mutlu yol ----------

    [Fact]
    public async Task Admin_and_staff_move_order_through_the_whole_flow_and_history_is_written()
    {
        var id = await CreateOrderAsync("C003", UserRole.Admin);
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        using var staff = await factory.CreateClientAsAsync(UserRole.Staff);
        var staffId = await SeedUserIdAsync(UserRole.Staff);

        await ChangeAsync(admin, id, OrderStatus.Submitted);
        await ChangeAsync(staff, id, OrderStatus.Approved, "Stok kontrol edildi");
        await ChangeAsync(staff, id, OrderStatus.Preparing);
        await ChangeAsync(admin, id, OrderStatus.Shipped);
        var order = await ChangeAsync(staff, id, OrderStatus.Delivered);

        order.Status.Should().Be(OrderStatus.Delivered);
        order.SubmittedAt.Should().NotBeNull();
        order.AllowedTransitions.Should().BeEmpty();
        order.History.Select(h => (h.FromStatus, h.ToStatus)).Should().Equal(
            (null, OrderStatus.Draft),
            (OrderStatus.Draft, OrderStatus.Submitted),
            (OrderStatus.Submitted, OrderStatus.Approved),
            (OrderStatus.Approved, OrderStatus.Preparing),
            (OrderStatus.Preparing, OrderStatus.Shipped),
            (OrderStatus.Shipped, OrderStatus.Delivered));
        var approved = order.History.Single(h => h.ToStatus == OrderStatus.Approved);
        approved.ChangedByUserId.Should().Be(staffId);
        approved.ChangedByName.Should().NotBeNullOrEmpty();
        approved.Note.Should().Be("Stok kontrol edildi");
        approved.ChangedAt.Should().BeCloseTo(DateTime.UtcNow, TimeSpan.FromMinutes(1));
        order.History.Select(h => h.ChangedAt).Should().BeInAscendingOrder();
    }

    [Fact]
    public async Task Detail_has_server_totals_as_text_items_and_allowed_transitions()
    {
        var id = await CreateOrderAsync("C003", UserRole.Admin);
        using var staff = await factory.CreateClientAsAsync(UserRole.Staff);

        var response = await staff.GetAsync($"{Path}/{id}");
        var json = await response.Content.ReadAsStringAsync();
        var order = JsonSerializer.Deserialize<OrderDto>(json, JsonOptions)!;

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        order.OrderNumber.Should().StartWith("SP-T");
        order.CustomerTitle.Should().Be("Test Eczanesi");
        order.Items.Should().ContainSingle().Which.Quantity.Should().Be(3);
        order.GrandTotal.Should().Be(order.SubtotalExVat + order.VatTotal);
        order.AllowedTransitions.Should().Equal(OrderStatus.Submitted, OrderStatus.Cancelled);
        using var doc = JsonDocument.Parse(json);
        doc.RootElement.GetProperty("grandTotal").ValueKind.Should().Be(JsonValueKind.String);
        doc.RootElement.GetProperty("status").GetString().Should().Be("Draft");
        doc.RootElement.GetProperty("createdAt").GetString().Should().EndWith("Z");
        doc.RootElement.GetProperty("history")[0].GetProperty("changedAt").GetString().Should().EndWith("Z");
    }

    [Fact]
    public async Task Cancel_is_possible_from_shipped_with_a_note()
    {
        var id = await CreateOrderAsync("C003", UserRole.Admin, OrderStatus.Shipped);
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var order = await ChangeAsync(admin, id, OrderStatus.Cancelled, "  Müşteri vazgeçti  ");

        order.Status.Should().Be(OrderStatus.Cancelled);
        order.History[^1].Note.Should().Be("Müşteri vazgeçti");
    }

    // ---------- 409: geçersiz geçiş ----------

    [Theory]
    [InlineData(OrderStatus.Draft, OrderStatus.Approved)]
    [InlineData(OrderStatus.Submitted, OrderStatus.Shipped)]
    [InlineData(OrderStatus.Approved, OrderStatus.Submitted)]
    [InlineData(OrderStatus.Delivered, OrderStatus.Cancelled)]
    [InlineData(OrderStatus.Cancelled, OrderStatus.Submitted)]
    [InlineData(OrderStatus.Submitted, OrderStatus.Submitted)]
    public async Task Invalid_transition_returns_409_and_changes_nothing(OrderStatus from, OrderStatus to)
    {
        var id = await CreateOrderAsync("C003", UserRole.Admin, from);
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        await ShouldBeProblemAsync(
            await admin.PostAsJsonAsync($"{Path}/{id}/status", Body(to)),
            HttpStatusCode.Conflict, OrderService.InvalidTransitionMessage(from, to));

        (await StatusInDbAsync(id)).Should().Be(from);
        (await HistoryCountAsync(id)).Should().Be(1);
    }

    [Fact]
    public async Task Double_click_second_request_gets_409()
    {
        var id = await CreateOrderAsync("C003", UserRole.Admin, OrderStatus.Submitted);
        using var staff = await factory.CreateClientAsAsync(UserRole.Staff);

        await ChangeAsync(staff, id, OrderStatus.Approved);
        var second = await staff.PostAsJsonAsync($"{Path}/{id}/status", Body(OrderStatus.Approved));

        second.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await HistoryCountAsync(id)).Should().Be(2);
    }

    // ---------- 403: rol ve sahiplik ----------

    [Theory]
    [InlineData(OrderStatus.Submitted)]
    [InlineData(OrderStatus.Cancelled)]
    public async Task Sales_rep_can_submit_or_cancel_own_draft(OrderStatus to)
    {
        var id = await CreateOrderAsync("C002", UserRole.SalesRep);
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);

        var before = await rep.GetFromJsonAsync<OrderDto>($"{Path}/{id}", JsonOptions);
        before!.AllowedTransitions.Should().Equal(OrderStatus.Submitted, OrderStatus.Cancelled);

        var order = await ChangeAsync(rep, id, to);
        order.Status.Should().Be(to);
        order.AllowedTransitions.Should().BeEmpty();
    }

    [Fact]
    public async Task Sales_rep_cannot_advance_own_submitted_order()
    {
        var id = await CreateOrderAsync("C002", UserRole.SalesRep, OrderStatus.Submitted);
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);

        foreach (var to in new[] { OrderStatus.Approved, OrderStatus.Cancelled })
        {
            await ShouldBeProblemAsync(
                await rep.PostAsJsonAsync($"{Path}/{id}/status", Body(to)), HttpStatusCode.Forbidden, Forbidden);
        }
        (await StatusInDbAsync(id)).Should().Be(OrderStatus.Submitted);
    }

    [Fact]
    public async Task Sales_rep_cannot_submit_a_draft_created_by_someone_else()
    {
        // Temsilcinin müşterisi, ama siparişi admin açmış: görebilir, değiştiremez.
        var id = await CreateOrderAsync("C002", UserRole.Admin);
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);

        var order = await rep.GetFromJsonAsync<OrderDto>($"{Path}/{id}", JsonOptions);
        order!.AllowedTransitions.Should().BeEmpty();
        await ShouldBeProblemAsync(
            await rep.PostAsJsonAsync($"{Path}/{id}/status", Body(OrderStatus.Submitted)), HttpStatusCode.Forbidden, Forbidden);
        (await StatusInDbAsync(id)).Should().Be(OrderStatus.Draft);
    }

    // ---------- Bayi (D-044) ----------

    [Theory]
    [InlineData(UserRole.Dealer)]
    [InlineData(UserRole.Admin)]
    public async Task Dealer_can_cancel_own_customers_submitted_order(UserRole createdBy)
    {
        var id = await CreateOrderAsync(SeedData.DealerCustomerCode, createdBy, OrderStatus.Submitted);
        using var dealer = await factory.CreateClientAsAsync(UserRole.Dealer);
        var dealerId = await SeedUserIdAsync(UserRole.Dealer);

        var before = await dealer.GetFromJsonAsync<OrderDto>($"{Path}/{id}", JsonOptions);
        before!.AllowedTransitions.Should().Equal(OrderStatus.Cancelled);

        var order = await ChangeAsync(dealer, id, OrderStatus.Cancelled, "Yanlış sipariş");

        order.Status.Should().Be(OrderStatus.Cancelled);
        order.History[^1].ChangedByUserId.Should().Be(dealerId);
        order.History[^1].Note.Should().Be("Yanlış sipariş");
        order.AllowedTransitions.Should().BeEmpty();
        (await StatusInDbAsync(id)).Should().Be(OrderStatus.Cancelled);
    }

    [Theory]
    [InlineData(OrderStatus.Draft, OrderStatus.Submitted, false)]
    [InlineData(OrderStatus.Draft, OrderStatus.Cancelled, false)]
    [InlineData(OrderStatus.Submitted, OrderStatus.Approved, false)]
    [InlineData(OrderStatus.Approved, OrderStatus.Cancelled, true)]
    [InlineData(OrderStatus.Preparing, OrderStatus.Cancelled, true)]
    [InlineData(OrderStatus.Shipped, OrderStatus.Cancelled, true)]
    public async Task Dealer_sees_own_order_but_cannot_change_it(OrderStatus from, OrderStatus to, bool tooLate)
    {
        var id = await CreateOrderAsync(SeedData.DealerCustomerCode, UserRole.Admin, from);
        using var dealer = await factory.CreateClientAsAsync(UserRole.Dealer);

        var order = await dealer.GetFromJsonAsync<OrderDto>($"{Path}/{id}", JsonOptions);
        if (from == OrderStatus.Submitted)
        {
            order!.AllowedTransitions.Should().Equal(OrderStatus.Cancelled);
        }
        else
        {
            order!.AllowedTransitions.Should().BeEmpty();
        }
        order.History.Should().NotBeEmpty();
        await ShouldBeProblemAsync(
            await dealer.PostAsJsonAsync($"{Path}/{id}/status", Body(to)),
            HttpStatusCode.Forbidden, tooLate ? OrderService.DealerCancelTooLateMessage : Forbidden);
        (await StatusInDbAsync(id)).Should().Be(from);
        (await HistoryCountAsync(id)).Should().Be(1);
    }

    [Fact]
    public async Task Dealer_cancelling_delivered_order_gets_409()
    {
        var id = await CreateOrderAsync(SeedData.DealerCustomerCode, UserRole.Admin, OrderStatus.Delivered);
        using var dealer = await factory.CreateClientAsAsync(UserRole.Dealer);

        await ShouldBeProblemAsync(
            await dealer.PostAsJsonAsync($"{Path}/{id}/status", Body(OrderStatus.Cancelled)),
            HttpStatusCode.Conflict, OrderService.InvalidTransitionMessage(OrderStatus.Delivered, OrderStatus.Cancelled));
        (await StatusInDbAsync(id)).Should().Be(OrderStatus.Delivered);
        (await HistoryCountAsync(id)).Should().Be(1);
    }

    // ---------- 400 ----------

    [Fact]
    public async Task Missing_unknown_or_numeric_status_and_long_note_return_400()
    {
        var id = await CreateOrderAsync("C003", UserRole.Admin);
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var responses = new[]
        {
            await admin.PostAsJsonAsync($"{Path}/{id}/status", new { note = "x" }),
            await admin.PostAsJsonAsync($"{Path}/{id}/status", new { toStatus = "Shipping" }),
            await admin.PostAsJsonAsync($"{Path}/{id}/status", new { toStatus = 2 }),
            await admin.PostAsJsonAsync($"{Path}/{id}/status", new { toStatus = "Submitted", note = new string('a', 501) }),
        };

        responses.Should().OnlyContain(r => r.StatusCode == HttpStatusCode.BadRequest);
        (await StatusInDbAsync(id)).Should().Be(OrderStatus.Draft);
    }

    // ---------- Veritabanı kısıtı ----------

    [Fact]
    public async Task Database_rejects_unknown_status_text()
    {
        var id = await CreateOrderAsync("C003", UserRole.Admin);
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        var act = () => db.Database.ExecuteSqlAsync($"UPDATE Orders SET Status = N'Lost' WHERE Id = {id}");

        await act.Should().ThrowAsync<Microsoft.Data.SqlClient.SqlException>().Where(e => e.Message.Contains("CK_Orders_Status"));
    }

    // ---------- Yardımcılar ----------

    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web)
    {
        Converters = { new System.Text.Json.Serialization.JsonStringEnumConverter() },
    };

    private static object Body(OrderStatus to, string? note = null) => new { toStatus = to.ToString(), note };

    private static async Task<OrderDto> ChangeAsync(HttpClient client, int id, OrderStatus to, string? note = null)
    {
        var response = await client.PostAsJsonAsync($"{Path}/{id}/status", Body(to, note));
        response.StatusCode.Should().Be(HttpStatusCode.OK, await response.Content.ReadAsStringAsync());
        return (await response.Content.ReadFromJsonAsync<OrderDto>(JsonOptions))!;
    }

    private static async Task ShouldBeProblemAsync(HttpResponseMessage response, HttpStatusCode status, string title)
    {
        response.StatusCode.Should().Be(status);
        (await response.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be(title);
    }

    private async Task<int> SeedUserIdAsync(UserRole role)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var email = TestAuth.SeedEmail(role);
        return await db.Users.Where(u => u.Email == email).Select(u => u.Id).SingleAsync();
    }

    /// <summary>
    /// Doğrudan veritabanına sipariş: bir satır, sunucu toplamları ve ilk geçmiş kaydı (→ Taslak).
    /// <paramref name="status"/> Taslak değilse sipariş o duruma ayarlanır; geçmiş yine tek kayıttır.
    /// </summary>
    private async Task<int> CreateOrderAsync(string customerCode, UserRole createdBy, OrderStatus status = OrderStatus.Draft)
    {
        var userId = await SeedUserIdAsync(createdBy);
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var customerId = await db.Customers.Where(c => c.Code == customerCode).Select(c => c.Id).SingleAsync();
        var product = await db.Products.OrderBy(p => p.Id).FirstAsync();
        var amounts = LineAmounts.Calculate(product.BasePrice, 3, product.VatRate, 0m);

        var order = new Order
        {
            OrderNumber = "SP-T" + Guid.NewGuid().ToString("N")[..16],
            CustomerId = customerId,
            CreatedByUserId = userId,
            Status = status,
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
            ChangedAt = DateTime.UtcNow.AddMinutes(-5),
        });
        db.Orders.Add(order);
        await db.SaveChangesAsync();
        return order.Id;
    }

    private async Task<OrderStatus> StatusInDbAsync(int id)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        return await db.Orders.Where(o => o.Id == id).Select(o => o.Status).SingleAsync();
    }

    private async Task<int> HistoryCountAsync(int id)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        return await db.OrderStatusHistory.CountAsync(h => h.OrderId == id);
    }
}
