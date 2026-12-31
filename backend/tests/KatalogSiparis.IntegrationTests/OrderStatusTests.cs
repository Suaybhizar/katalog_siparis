using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using KatalogSiparis.Application.Orders;
using KatalogSiparis.Application.Users;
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
        var (staffUser, staff) = await factory.CreateSignedInUserAsync(UserRole.Staff, canChangeOrderStatus: true);
        using var _ = staff;
        var staffId = staffUser.Id;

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
        // İzin veren yalnızca izin sayesinde yapılan geçişlerde yazılır; Admin'inkilerde boş.
        var adminName = await SeedAdminNameAsync();
        order.History.Select(h => h.AuthorizedByName).Should().Equal(null, null, adminName, adminName, null, adminName);
    }

    [Fact]
    public async Task Detail_has_server_totals_as_text_items_and_allowed_transitions()
    {
        var id = await CreateOrderAsync("C003", UserRole.Admin);
        var (_, staff) = await factory.CreateSignedInUserAsync(UserRole.Staff, canChangeOrderStatus: true);
        using var client = staff;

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
        var (_, staff) = await factory.CreateSignedInUserAsync(UserRole.Staff, canChangeOrderStatus: true);
        using var client = staff;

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
        // Gönderdiği kendi siparişini onaylanmadan iptal edebilir (D-057); İptal son durumdur.
        order.AllowedTransitions.Should().Equal(to == OrderStatus.Submitted ? [OrderStatus.Cancelled] : Array.Empty<OrderStatus>());
    }

    [Fact]
    public async Task Sales_rep_cannot_advance_own_submitted_order()
    {
        var id = await CreateOrderAsync("C002", UserRole.SalesRep, OrderStatus.Submitted);
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);

        await ShouldBeProblemAsync(
            await rep.PostAsJsonAsync($"{Path}/{id}/status", Body(OrderStatus.Approved)),
            HttpStatusCode.Forbidden, OrderService.NoPermissionMessage);
        (await StatusInDbAsync(id)).Should().Be(OrderStatus.Submitted);

        // İptal izin istemez: kendi siparişi, henüz onaylanmadı (D-057).
        var order = await ChangeAsync(rep, id, OrderStatus.Cancelled);
        order.History[^1].AuthorizedByName.Should().BeNull();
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
            await rep.PostAsJsonAsync($"{Path}/{id}/status", Body(OrderStatus.Submitted)),
            HttpStatusCode.Forbidden, OrderService.NoPermissionMessage);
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

    // ---------- Yönetici izni (D-057) ----------

    [Theory]
    [InlineData(UserRole.Staff, OrderStatus.Draft, OrderStatus.Submitted)]
    [InlineData(UserRole.Staff, OrderStatus.Submitted, OrderStatus.Approved)]
    [InlineData(UserRole.Staff, OrderStatus.Submitted, OrderStatus.Cancelled)]
    [InlineData(UserRole.SalesRep, OrderStatus.Draft, OrderStatus.Submitted)]
    [InlineData(UserRole.SalesRep, OrderStatus.Submitted, OrderStatus.Approved)]
    [InlineData(UserRole.SalesRep, OrderStatus.Submitted, OrderStatus.Cancelled)]
    public async Task Without_permission_someone_elses_order_cannot_be_changed(UserRole role, OrderStatus from, OrderStatus to)
    {
        var (user, client) = await factory.CreateSignedInUserAsync(role);
        using var _ = client;
        var customerId = await CreateCustomerAsync(role == UserRole.SalesRep ? user.Id : null);
        var id = await CreateOrderForAsync(customerId, await SeedUserIdAsync(UserRole.Admin), from);

        var order = await client.GetFromJsonAsync<OrderDto>($"{Path}/{id}", JsonOptions);
        order!.AllowedTransitions.Should().BeEmpty();
        await ShouldBeProblemAsync(
            await client.PostAsJsonAsync($"{Path}/{id}/status", Body(to)),
            HttpStatusCode.Forbidden, OrderService.NoPermissionMessage);
        (await StatusInDbAsync(id)).Should().Be(from);
        (await HistoryCountAsync(id)).Should().Be(1);
    }

    [Fact]
    public async Task Permitted_staff_runs_the_whole_flow_and_every_entry_names_changer_and_authorizer()
    {
        var (user, staff) = await factory.CreateSignedInUserAsync(UserRole.Staff, canChangeOrderStatus: true);
        using var client = staff;
        var id = await CreateOrderAsync("C003", UserRole.Admin);

        OrderDto order = null!;
        foreach (var to in new[]
        {
            OrderStatus.Submitted, OrderStatus.Approved, OrderStatus.Preparing, OrderStatus.Shipped, OrderStatus.Delivered,
        })
        {
            order = await ChangeAsync(staff, id, to);
        }

        var adminName = await SeedAdminNameAsync();
        var changes = order.History.Skip(1).ToList();
        changes.Should().HaveCount(5);
        changes.Should().OnlyContain(h => h.ChangedByUserId == user.Id && h.AuthorizedByName == adminName);
        var adminId = await SeedUserIdAsync(UserRole.Admin);
        (await AuthorizersInDbAsync(id)).Should().Equal(null, adminId, adminId, adminId, adminId, adminId);
    }

    [Fact]
    public async Task Permitted_sales_rep_advances_own_customers_order_but_gets_404_for_another_reps_customer()
    {
        var (rep, client) = await factory.CreateSignedInUserAsync(UserRole.SalesRep, canChangeOrderStatus: true);
        using var _ = client;
        var otherRep = await factory.CreateUserAsync(TestAuth.NewPassword(), UserRole.SalesRep);
        var adminId = await SeedUserIdAsync(UserRole.Admin);
        var mine = await CreateOrderForAsync(await CreateCustomerAsync(rep.Id), adminId, OrderStatus.Submitted);
        var theirs = await CreateOrderForAsync(await CreateCustomerAsync(otherRep.Id), adminId, OrderStatus.Submitted);

        var order = await ChangeAsync(client, mine, OrderStatus.Approved);
        order.Status.Should().Be(OrderStatus.Approved);
        order.History[^1].ChangedByUserId.Should().Be(rep.Id);
        order.History[^1].AuthorizedByName.Should().Be(await SeedAdminNameAsync());

        await ShouldBeProblemAsync(await client.GetAsync($"{Path}/{theirs}"), HttpStatusCode.NotFound, OrderService.NotFoundMessage);
        await ShouldBeProblemAsync(
            await client.PostAsJsonAsync($"{Path}/{theirs}/status", Body(OrderStatus.Approved)),
            HttpStatusCode.NotFound, OrderService.NotFoundMessage);
        (await StatusInDbAsync(theirs)).Should().Be(OrderStatus.Submitted);
        (await HistoryCountAsync(theirs)).Should().Be(1);
    }

    [Fact]
    public async Task Revoked_permission_stops_the_same_token_and_keeps_old_history()
    {
        var (user, staff) = await factory.CreateSignedInUserAsync(UserRole.Staff, canChangeOrderStatus: true);
        using var client = staff;
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var id = await CreateOrderAsync("C003", UserRole.Admin, OrderStatus.Submitted);
        await ChangeAsync(staff, id, OrderStatus.Approved);

        var dto = (await admin.GetFromJsonAsync<UserDto>($"/api/v1/users/{user.Id}"))!;
        (await admin.PutAsJsonAsync($"/api/v1/users/{user.Id}",
            new { fullName = dto.FullName, role = "Staff", isActive = true, rowVersion = dto.RowVersion, canChangeOrderStatus = false }))
            .StatusCode.Should().Be(HttpStatusCode.OK);

        await ShouldBeProblemAsync(
            await staff.PostAsJsonAsync($"{Path}/{id}/status", Body(OrderStatus.Preparing)),
            HttpStatusCode.Forbidden, OrderService.NoPermissionMessage);
        var order = (await staff.GetFromJsonAsync<OrderDto>($"{Path}/{id}", JsonOptions))!;
        order.Status.Should().Be(OrderStatus.Approved);
        order.AllowedTransitions.Should().BeEmpty();
        order.History.Should().HaveCount(2);
        order.History[^1].AuthorizedByName.Should().Be(await SeedAdminNameAsync());
        (await AuthorizersInDbAsync(id))[^1].Should().Be(await SeedUserIdAsync(UserRole.Admin));
    }

    [Theory]
    [InlineData(UserRole.Staff)]
    [InlineData(UserRole.SalesRep)]
    public async Task Without_permission_own_submitted_order_can_be_cancelled_but_not_after_approval(UserRole role)
    {
        var (user, client) = await factory.CreateSignedInUserAsync(role);
        using var _ = client;
        var customerId = await CreateCustomerAsync(role == UserRole.SalesRep ? user.Id : null);
        var submitted = await CreateOrderForAsync(customerId, user.Id, OrderStatus.Submitted);
        var approved = await CreateOrderForAsync(customerId, user.Id, OrderStatus.Approved);

        var before = await client.GetFromJsonAsync<OrderDto>($"{Path}/{submitted}", JsonOptions);
        before!.AllowedTransitions.Should().Equal(OrderStatus.Cancelled);
        var order = await ChangeAsync(client, submitted, OrderStatus.Cancelled);
        order.Status.Should().Be(OrderStatus.Cancelled);
        order.History[^1].AuthorizedByName.Should().BeNull();
        (await AuthorizersInDbAsync(submitted)).Should().OnlyContain(a => a == null);

        await ShouldBeProblemAsync(
            await client.PostAsJsonAsync($"{Path}/{approved}/status", Body(OrderStatus.Cancelled)),
            HttpStatusCode.Forbidden, OrderService.NoPermissionMessage);
        (await StatusInDbAsync(approved)).Should().Be(OrderStatus.Approved);
        (await HistoryCountAsync(approved)).Should().Be(1);
    }

    [Theory]
    [InlineData(UserRole.Staff)]
    [InlineData(UserRole.SalesRep)]
    public async Task Permitted_user_cancelling_own_submitted_order_has_no_authorizer(UserRole role)
    {
        var (user, client) = await factory.CreateSignedInUserAsync(role, canChangeOrderStatus: true);
        using var _ = client;
        var customerId = await CreateCustomerAsync(role == UserRole.SalesRep ? user.Id : null);
        var id = await CreateOrderForAsync(customerId, user.Id, OrderStatus.Submitted);

        var order = await ChangeAsync(client, id, OrderStatus.Cancelled);

        order.History[^1].AuthorizedByName.Should().BeNull();
        (await AuthorizersInDbAsync(id)).Should().OnlyContain(a => a == null);
    }

    [Fact]
    public async Task Dealer_never_sees_the_authorizer()
    {
        var (_, staff) = await factory.CreateSignedInUserAsync(UserRole.Staff, canChangeOrderStatus: true);
        using var client = staff;
        var id = await CreateOrderAsync(SeedData.DealerCustomerCode, UserRole.Admin, OrderStatus.Submitted);
        var changed = await ChangeAsync(staff, id, OrderStatus.Approved);
        changed.History[^1].AuthorizedByName.Should().Be(await SeedAdminNameAsync());
        using var dealer = await factory.CreateClientAsAsync(UserRole.Dealer);

        var order = (await dealer.GetFromJsonAsync<OrderDto>($"{Path}/{id}", JsonOptions))!;

        order.History.Should().HaveCount(2);
        order.History.Should().OnlyContain(h => h.AuthorizedByName == null);
    }

    [Theory]
    [InlineData(UserRole.Staff, true)]
    [InlineData(UserRole.Staff, false)]
    [InlineData(UserRole.SalesRep, true)]
    [InlineData(UserRole.SalesRep, false)]
    public async Task Invalid_transition_returns_409_before_permission_is_considered(UserRole role, bool permitted)
    {
        var (user, client) = await factory.CreateSignedInUserAsync(role, permitted);
        using var _ = client;
        var customerId = await CreateCustomerAsync(role == UserRole.SalesRep ? user.Id : null);
        var id = await CreateOrderForAsync(customerId, await SeedUserIdAsync(UserRole.Admin), OrderStatus.Submitted);

        await ShouldBeProblemAsync(
            await client.PostAsJsonAsync($"{Path}/{id}/status", Body(OrderStatus.Delivered)),
            HttpStatusCode.Conflict, OrderService.InvalidTransitionMessage(OrderStatus.Submitted, OrderStatus.Delivered));
        (await HistoryCountAsync(id)).Should().Be(1);
    }

    [Fact]
    public async Task Deactivated_users_old_token_cannot_use_the_permission()
    {
        var (user, staff) = await factory.CreateSignedInUserAsync(UserRole.Staff, canChangeOrderStatus: true);
        using var client = staff;
        var id = await CreateOrderAsync("C003", UserRole.Admin, OrderStatus.Submitted);
        await UpdateUserInDbAsync(user.Id, u => u.IsActive = false);

        await ShouldBeProblemAsync(
            await staff.PostAsJsonAsync($"{Path}/{id}/status", Body(OrderStatus.Approved)),
            HttpStatusCode.Forbidden, OrderService.NoPermissionMessage);
        (await StatusInDbAsync(id)).Should().Be(OrderStatus.Submitted);
        (await HistoryCountAsync(id)).Should().Be(1);
    }

    [Fact]
    public async Task Old_token_of_a_user_whose_role_changed_cannot_use_the_permission()
    {
        var (user, staff) = await factory.CreateSignedInUserAsync(UserRole.Staff, canChangeOrderStatus: true);
        using var client = staff;
        var id = await CreateOrderAsync("C003", UserRole.Admin, OrderStatus.Submitted);
        // İzin DB'de duruyor ama token'daki rol artık kullanıcının rolü değil.
        await UpdateUserInDbAsync(user.Id, u => u.Role = UserRole.SalesRep);

        var order = await staff.GetFromJsonAsync<OrderDto>($"{Path}/{id}", JsonOptions);
        order!.AllowedTransitions.Should().BeEmpty();
        await ShouldBeProblemAsync(
            await staff.PostAsJsonAsync($"{Path}/{id}/status", Body(OrderStatus.Approved)),
            HttpStatusCode.Forbidden, OrderService.NoPermissionMessage);
        (await StatusInDbAsync(id)).Should().Be(OrderStatus.Submitted);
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
        int customerId;
        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            customerId = await db.Customers.Where(c => c.Code == customerCode).Select(c => c.Id).SingleAsync();
        }
        return await CreateOrderForAsync(customerId, await SeedUserIdAsync(createdBy), status);
    }

    private async Task<int> CreateOrderForAsync(int customerId, int userId, OrderStatus status)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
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

    /// <summary>Testin kendi müşterisi: seed müşterilerin temsilci ataması değişmesin.</summary>
    private async Task<int> CreateCustomerAsync(int? salesRepUserId)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var customer = new Customer
        {
            Code = "T" + Guid.NewGuid().ToString("N")[..12],
            Title = "İzin Testi Müşterisi",
            SalesRepUserId = salesRepUserId,
        };
        db.Customers.Add(customer);
        await db.SaveChangesAsync();
        return customer.Id;
    }

    private async Task UpdateUserInDbAsync(int userId, Action<User> change)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var user = await db.Users.SingleAsync(u => u.Id == userId);
        change(user);
        await db.SaveChangesAsync();
    }

    private async Task<string> SeedAdminNameAsync()
    {
        var id = await SeedUserIdAsync(UserRole.Admin);
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        return await db.Users.Where(u => u.Id == id).Select(u => u.FullName).SingleAsync();
    }

    private async Task<List<int?>> AuthorizersInDbAsync(int orderId)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        return await db.OrderStatusHistory.Where(h => h.OrderId == orderId)
            .OrderBy(h => h.ChangedAt).ThenBy(h => h.Id)
            .Select(h => h.AuthorizedByUserId)
            .ToListAsync();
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
