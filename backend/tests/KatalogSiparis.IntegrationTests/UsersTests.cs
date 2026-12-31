using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using KatalogSiparis.Application.Auth;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Users;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>/api/v1/users: yalnızca admin; doğrulama, çakışma, oturum kapatma.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class UsersTests(ApiFactory factory)
{
    private const string UsersPath = "/api/v1/users";

    // ---------- Yetki ----------

    [Fact]
    public async Task Without_token_returns_401()
    {
        using var client = factory.CreateClient();

        (await client.GetAsync(UsersPath)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await client.PostAsJsonAsync(UsersPath, NewUser("Staff"))).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Theory]
    [InlineData(UserRole.Staff)]
    [InlineData(UserRole.SalesRep)]
    [InlineData(UserRole.Dealer)]
    public async Task Non_admin_roles_get_403_on_every_endpoint(UserRole role)
    {
        using var client = await factory.CreateClientAsAsync(role);
        var adminId = await SeedUserIdAsync(UserRole.Admin);

        var responses = new[]
        {
            await client.GetAsync(UsersPath),
            await client.GetAsync($"{UsersPath}/{adminId}"),
            await client.PostAsJsonAsync(UsersPath, NewUser("Admin")),
            await client.PutAsJsonAsync($"{UsersPath}/{adminId}", new { fullName = "X", role = "Dealer", isActive = true, rowVersion = "AAAAAAAAAAA=" }),
            await client.PostAsJsonAsync($"{UsersPath}/{adminId}/password", new { newPassword = "Yeni-sifre-123" }),
        };

        foreach (var response in responses)
        {
            response.StatusCode.Should().Be(HttpStatusCode.Forbidden);
            (await response.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be("Bu işlem için yetkiniz yok.");
        }
    }

    // ---------- Müşteri unvanı ----------

    [Fact]
    public async Task Dealer_responses_include_customer_title_and_role_change_clears_it()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CustomerIdAsync("C002");
        string title;
        await using (var scope = factory.Services.CreateAsyncScope())
        {
            title = await scope.ServiceProvider.GetRequiredService<AppDbContext>()
                .Customers.Where(c => c.Id == customerId).Select(c => c.Title).SingleAsync();
        }

        var created = await admin.PostAsJsonAsync(UsersPath, NewUser("Dealer", customerId));
        var user = (await created.Content.ReadFromJsonAsync<UserDto>())!;
        user.CustomerTitle.Should().Be(title);
        (await admin.GetFromJsonAsync<UserDto>($"{UsersPath}/{user.Id}"))!.CustomerTitle.Should().Be(title);
        var list = await admin.GetFromJsonAsync<PagedResult<UserDto>>($"{UsersPath}?role=Dealer&pageSize=100");
        list!.Items.Single(u => u.Id == user.Id).CustomerTitle.Should().Be(title);

        var changed = await admin.PutAsJsonAsync($"{UsersPath}/{user.Id}",
            new { fullName = "X", role = "Staff", customerId = (int?)null, isActive = true, rowVersion = user.RowVersion });
        (await changed.Content.ReadFromJsonAsync<UserDto>())!.CustomerTitle.Should().BeNull();
    }

    // ---------- Ekleme ----------

    [Fact]
    public async Task Admin_creates_dealer_who_can_log_in_and_response_has_no_secrets()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = await CustomerIdAsync("C002");
        var input = NewUser("Dealer", customerId);

        var response = await admin.PostAsJsonAsync(UsersPath, input);

        response.StatusCode.Should().Be(HttpStatusCode.Created);
        response.Headers.Location.Should().NotBeNull();
        var json = await response.Content.ReadAsStringAsync();
        json.Should().NotContainEquivalentOf("password").And.NotContainEquivalentOf("failedLoginCount");
        var user = (await response.Content.ReadFromJsonAsync<UserDto>())!;
        user.Role.Should().Be("Dealer");
        user.CustomerId.Should().Be(customerId);
        user.Email.Should().Be(input.email.ToLowerInvariant());

        using var client = factory.CreateClient();
        var auth = await client.LoginAsync(input.email, input.password);
        auth.User.CustomerId.Should().Be(customerId);

        await using var scope = factory.Services.CreateAsyncScope();
        var audit = await scope.ServiceProvider.GetRequiredService<AppDbContext>().AuditLogs
            .SingleAsync(a => a.Action == UserService.CreatedAction && a.EntityId == user.Id.ToString(System.Globalization.CultureInfo.InvariantCulture));
        audit.UserId.Should().Be(await SeedUserIdAsync(UserRole.Admin), "işlemi yapan admin");
        audit.NewValues.Should().NotContain(input.email).And.NotContain(input.password);
    }

    [Fact]
    public async Task Same_email_in_different_case_returns_409()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var input = NewUser("Staff");
        (await admin.PostAsJsonAsync(UsersPath, input)).StatusCode.Should().Be(HttpStatusCode.Created);

        var response = await admin.PostAsJsonAsync(UsersPath, input with { email = input.email.ToUpperInvariant() });

        response.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await response.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be(UserService.DuplicateEmailMessage);
    }

    [Theory]
    [InlineData("gecersiz-eposta", "Gecerli-sifre-123", "Staff", false, "Email")]
    [InlineData(null, "kisa1", "Staff", false, "Password")]
    [InlineData(null, "sadeceharflerdensifre", "Staff", false, "Password")]
    [InlineData(null, "Gecerli-sifre-123", "Dealer", false, "CustomerId")]
    [InlineData(null, "Gecerli-sifre-123", "Staff", true, "CustomerId")]
    public async Task Invalid_input_returns_400_with_field_error(string? email, string password, string role, bool withCustomer, string field)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customerId = withCustomer ? await CustomerIdAsync("C001") : (int?)null;
        var input = NewUser(role, customerId) with { password = password };
        if (email is not null)
        {
            input = input with { email = email };
        }

        var response = await admin.PostAsJsonAsync(UsersPath, input);

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        var problem = (await response.Content.ReadFromJsonAsync<HttpValidationProblemDetails>())!;
        problem.Errors.Should().ContainKey(field);
    }

    [Fact]
    public async Task Unknown_customer_returns_400()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var response = await admin.PostAsJsonAsync(UsersPath, NewUser("Dealer", 999_999));

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await response.Content.ReadFromJsonAsync<HttpValidationProblemDetails>())!.Errors["CustomerId"]
            .Should().Contain("Seçilen müşteri bulunamadı.");
    }

    [Fact]
    public async Task Numeric_role_is_rejected()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var input = NewUser("Staff");

        var response = await admin.PostAsJsonAsync(UsersPath, new { input.email, input.password, input.fullName, role = 1 });

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    // ---------- Okuma ----------

    [Fact]
    public async Task List_is_paged_and_page_size_is_capped()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var page = await admin.GetFromJsonAsync<PagedResult<UserDto>>($"{UsersPath}?page=1&pageSize=2");
        page!.Items.Should().HaveCount(2);
        page.TotalCount.Should().BeGreaterThanOrEqualTo(4);
        page.PageSize.Should().Be(2);

        (await admin.GetAsync($"{UsersPath}?pageSize={Paging.MaxPageSize + 1}")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await admin.GetAsync($"{UsersPath}?page=0")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    [Fact]
    public async Task Unknown_user_returns_404()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var get = await admin.GetAsync($"{UsersPath}/999999");
        var put = await admin.PutAsJsonAsync($"{UsersPath}/999999", new { fullName = "X", role = "Staff", isActive = true, rowVersion = "AAAAAAAAAAA=" });
        var password = await admin.PostAsJsonAsync($"{UsersPath}/999999/password", new { newPassword = "Yeni-sifre-123" });

        foreach (var response in new[] { get, put, password })
        {
            response.StatusCode.Should().Be(HttpStatusCode.NotFound);
            (await response.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be(UserService.NotFoundMessage);
        }
    }

    // ---------- Güncelleme ----------

    [Fact]
    public async Task Deactivating_user_ends_their_sessions()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var (user, password) = await CreateViaApiAsync(admin, "SalesRep");
        using var client = factory.CreateClient();
        var session = await client.LoginAsync(user.Email, password);

        var response = await admin.PutAsJsonAsync($"{UsersPath}/{user.Id}",
            new { fullName = user.FullName, role = "SalesRep", isActive = false, rowVersion = user.RowVersion });

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        (await response.Content.ReadFromJsonAsync<UserDto>())!.IsActive.Should().BeFalse();
        (await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(session.RefreshToken)))
            .StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await client.PostLoginAsync(user.Email, password)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task Role_change_ends_sessions_so_new_token_carries_new_role()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var (user, password) = await CreateViaApiAsync(admin, "Staff");
        using var client = factory.CreateClient();
        var session = await client.LoginAsync(user.Email, password);

        (await admin.PutAsJsonAsync($"{UsersPath}/{user.Id}",
            new { fullName = user.FullName, role = "SalesRep", isActive = true, rowVersion = user.RowVersion }))
            .StatusCode.Should().Be(HttpStatusCode.OK);

        (await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(session.RefreshToken)))
            .StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await client.LoginAsync(user.Email, password)).User.Role.Should().Be("SalesRep");
    }

    [Fact]
    public async Task Stale_row_version_returns_409()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var (user, _) = await CreateViaApiAsync(admin, "Staff");

        (await admin.PutAsJsonAsync($"{UsersPath}/{user.Id}",
            new { fullName = "Birinci Değişiklik", role = "Staff", isActive = true, rowVersion = user.RowVersion }))
            .StatusCode.Should().Be(HttpStatusCode.OK);
        var stale = await admin.PutAsJsonAsync($"{UsersPath}/{user.Id}",
            new { fullName = "İkinci Değişiklik", role = "Staff", isActive = true, rowVersion = user.RowVersion });

        stale.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await admin.GetFromJsonAsync<UserDto>($"{UsersPath}/{user.Id}"))!.FullName.Should().Be("Birinci Değişiklik");
    }

    [Theory]
    [InlineData("Admin", false)]
    [InlineData("Staff", true)]
    public async Task Admin_cannot_deactivate_self_or_change_own_role(string role, bool isActive)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var self = (await admin.GetFromJsonAsync<UserDto>($"{UsersPath}/{await SeedUserIdAsync(UserRole.Admin)}"))!;

        var response = await admin.PutAsJsonAsync($"{UsersPath}/{self.Id}",
            new { fullName = self.FullName, role, isActive, rowVersion = self.RowVersion });

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await response.Content.ReadFromJsonAsync<HttpValidationProblemDetails>())!.Errors["IsActive"]
            .Should().Contain(UserService.SelfChangeMessage);
    }

    // ---------- Sipariş durumu izni (D-057) ----------

    [Theory]
    [InlineData("Staff")]
    [InlineData("SalesRep")]
    public async Task Admin_can_grant_permission_when_creating_user_and_it_is_audited(string role)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var adminId = await SeedUserIdAsync(UserRole.Admin);
        var adminName = (await GetUserAsync(admin, adminId)).FullName;
        var input = NewUser(role);

        var response = await admin.PostAsJsonAsync(UsersPath,
            new { input.email, input.password, input.fullName, input.role, canChangeOrderStatus = true });

        response.StatusCode.Should().Be(HttpStatusCode.Created);
        var created = (await response.Content.ReadFromJsonAsync<UserDto>())!;
        var fetched = await GetUserAsync(admin, created.Id);
        var list = await admin.GetFromJsonAsync<PagedResult<UserDto>>($"{UsersPath}?role={role}&isActive=true&pageSize=100");
        var total = list!.TotalCount;
        var lastPage = await admin.GetFromJsonAsync<PagedResult<UserDto>>(
            $"{UsersPath}?role={role}&page={(total + 99) / 100}&pageSize=100");
        foreach (var dto in new[] { created, fetched, lastPage!.Items.Single(u => u.Id == created.Id) })
        {
            dto.CanChangeOrderStatus.Should().BeTrue();
            dto.OrderStatusGrantedByName.Should().Be(adminName);
            dto.OrderStatusGrantedAt.Should().BeCloseTo(DateTime.UtcNow, TimeSpan.FromMinutes(1));
            dto.OrderStatusGrantedAt!.Value.Kind.Should().Be(DateTimeKind.Utc);
        }
        (await GrantorInDbAsync(created.Id)).Should().Be(adminId);

        var audit = await LastAuditAsync(created.Id, UserService.CreatedAction);
        audit.OldValues.Should().BeNull();
        ShouldRecordPermission(audit.NewValues, true, adminId);
        audit.NewValues.Should().NotContain(input.email.ToLowerInvariant()).And.NotContain(adminName)
            .And.NotContain("FullName").And.NotContain("Email");
    }

    [Theory]
    [InlineData("Staff", null)]
    [InlineData("Staff", false)]
    [InlineData("SalesRep", null)]
    [InlineData("Admin", false)]
    public async Task User_created_without_permission_has_none(string role, bool? canChangeOrderStatus)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var input = NewUser(role);

        var response = await admin.PostAsJsonAsync(UsersPath,
            new { input.email, input.password, input.fullName, input.role, canChangeOrderStatus });

        response.StatusCode.Should().Be(HttpStatusCode.Created);
        ShouldHaveNoPermission((await response.Content.ReadFromJsonAsync<UserDto>())!);
    }

    [Theory]
    [InlineData("Admin")]
    [InlineData("Dealer")]
    public async Task Permission_for_admin_or_dealer_returns_400(string role)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        int? customerId = role == "Dealer" ? await CustomerIdAsync("C002") : null;
        var input = NewUser(role, customerId);

        var create = await admin.PostAsJsonAsync(UsersPath,
            new { input.email, input.password, input.fullName, input.role, input.customerId, canChangeOrderStatus = true });

        var existing = await admin.PostAsJsonAsync(UsersPath, input);
        existing.StatusCode.Should().Be(HttpStatusCode.Created, "reddedilen istek kullanıcı açmamalı");
        var user = (await existing.Content.ReadFromJsonAsync<UserDto>())!;
        var update = await PutPermissionAsync(admin, user, role, true);

        foreach (var response in new[] { create, update })
        {
            response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
            (await response.Content.ReadFromJsonAsync<HttpValidationProblemDetails>())!.Errors
                .Should().ContainKey("CanChangeOrderStatus");
        }
        ShouldHaveNoPermission(await GetUserAsync(admin, user.Id));
    }

    [Fact]
    public async Task Update_grants_keeps_first_grantor_and_revokes()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var adminId = await SeedUserIdAsync(UserRole.Admin);
        var (secondAdmin, second) = await factory.CreateSignedInUserAsync(UserRole.Admin);
        using var _ = second;
        var (user, _) = await CreateViaApiAsync(admin, "Staff");

        // Verme
        (await PutPermissionAsync(admin, user, "Staff", true)).StatusCode.Should().Be(HttpStatusCode.OK);
        var granted = await GetUserAsync(admin, user.Id);
        granted.CanChangeOrderStatus.Should().BeTrue();
        (await GrantorInDbAsync(user.Id)).Should().Be(adminId);
        var audit = await LastAuditAsync(user.Id, UserService.UpdatedAction);
        ShouldRecordPermission(audit.OldValues, false, null);
        ShouldRecordPermission(audit.NewValues, true, adminId);
        audit.NewValues.Should().NotContain(user.Email).And.NotContain("FullName").And.NotContain("Email");

        // Alan gönderilmezse, null veya yeniden true ise ilk veren ve tarih aynen kalır.
        var omitted = await second.PutAsJsonAsync($"{UsersPath}/{user.Id}",
            new { fullName = "Yeni Ad", role = "Staff", isActive = true, rowVersion = granted.RowVersion });
        await ShouldKeepGrantAsync(omitted, granted, adminId);
        await ShouldKeepGrantAsync(await PutPermissionAsync(second, await GetUserAsync(admin, user.Id), "Staff", null), granted, adminId);
        await ShouldKeepGrantAsync(await PutPermissionAsync(second, await GetUserAsync(admin, user.Id), "Staff", true), granted, adminId);
        secondAdmin.Id.Should().NotBe(adminId);

        // Kaldırma
        var revoked = await PutPermissionAsync(second, await GetUserAsync(admin, user.Id), "Staff", false);
        revoked.StatusCode.Should().Be(HttpStatusCode.OK);
        ShouldHaveNoPermission((await revoked.Content.ReadFromJsonAsync<UserDto>())!);
        ShouldHaveNoPermission(await GetUserAsync(admin, user.Id));
        (await GrantorInDbAsync(user.Id)).Should().BeNull();
        audit = await LastAuditAsync(user.Id, UserService.UpdatedAction);
        ShouldRecordPermission(audit.OldValues, true, adminId);
        ShouldRecordPermission(audit.NewValues, false, null);

        // İzinsizken alan gönderilmezse izin doğmaz.
        (await PutPermissionAsync(admin, await GetUserAsync(admin, user.Id), "Staff", null)).StatusCode.Should().Be(HttpStatusCode.OK);
        ShouldHaveNoPermission(await GetUserAsync(admin, user.Id));
    }

    [Theory]
    [InlineData("Staff", "SalesRep")]
    [InlineData("SalesRep", "Staff")]
    [InlineData("Staff", "Admin")]
    [InlineData("SalesRep", "Dealer")]
    public async Task Role_change_drops_permission(string from, string to)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var (user, _) = await CreateViaApiAsync(admin, from);
        (await PutPermissionAsync(admin, user, from, true)).StatusCode.Should().Be(HttpStatusCode.OK);
        var granted = await GetUserAsync(admin, user.Id);
        int? customerId = to == "Dealer" ? await CustomerIdAsync("C002") : null;

        var response = await admin.PutAsJsonAsync($"{UsersPath}/{user.Id}",
            new { fullName = user.FullName, role = to, customerId, isActive = true, rowVersion = granted.RowVersion });

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        ShouldHaveNoPermission((await response.Content.ReadFromJsonAsync<UserDto>())!);
        (await GrantorInDbAsync(user.Id)).Should().BeNull();
    }

    [Fact]
    public async Task Role_change_with_explicit_true_is_a_new_grant()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var (secondAdmin, second) = await factory.CreateSignedInUserAsync(UserRole.Admin);
        using var _ = second;
        var (user, _) = await CreateViaApiAsync(admin, "Staff");
        (await PutPermissionAsync(admin, user, "Staff", true)).StatusCode.Should().Be(HttpStatusCode.OK);
        var granted = await GetUserAsync(admin, user.Id);

        var response = await PutPermissionAsync(second, granted, "SalesRep", true);

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        var changed = await GetUserAsync(admin, user.Id);
        changed.CanChangeOrderStatus.Should().BeTrue();
        changed.OrderStatusGrantedAt.Should().BeAfter(granted.OrderStatusGrantedAt!.Value);
        (await GrantorInDbAsync(user.Id)).Should().Be(secondAdmin.Id);
    }

    [Theory]
    [InlineData("Staff")]
    [InlineData("SalesRep")]
    [InlineData("Dealer")]
    public async Task Other_roles_cannot_grant_themselves_permission(string role)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        int? customerId = role == "Dealer" ? await CustomerIdAsync("C002") : null;
        var input = NewUser(role, customerId);
        var created = await admin.PostAsJsonAsync(UsersPath, input);
        created.StatusCode.Should().Be(HttpStatusCode.Created);
        var user = (await created.Content.ReadFromJsonAsync<UserDto>())!;
        using var client = factory.CreateClient();
        var auth = await client.LoginAsync(user.Email, input.password);
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", auth.AccessToken);

        var response = await PutPermissionAsync(client, user, role, true);

        response.StatusCode.Should().Be(HttpStatusCode.Forbidden);
        ShouldHaveNoPermission(await GetUserAsync(admin, user.Id));
    }

    // ---------- Şifre sıfırlama ----------

    [Fact]
    public async Task Password_reset_unlocks_account_ends_sessions_and_new_password_works()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var (user, oldPassword) = await CreateViaApiAsync(admin, "Staff");
        using var client = factory.CreateClient();
        var session = await client.LoginAsync(user.Email, oldPassword);
        for (var i = 0; i < LockoutPolicy.Default.MaxFailedAttempts; i++)
        {
            await client.PostLoginAsync(user.Email, "yanlis-sifre-123");
        }
        (await admin.GetFromJsonAsync<UserDto>($"{UsersPath}/{user.Id}"))!.IsLockedOut.Should().BeTrue();

        var newPassword = TestAuth.NewPassword();
        (await admin.PostAsJsonAsync($"{UsersPath}/{user.Id}/password", new { newPassword }))
            .StatusCode.Should().Be(HttpStatusCode.NoContent);

        (await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(session.RefreshToken)))
            .StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await client.PostLoginAsync(user.Email, oldPassword)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await client.PostLoginAsync(user.Email, newPassword)).StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Weak_new_password_returns_400()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var (user, _) = await CreateViaApiAsync(admin, "Staff");

        var response = await admin.PostAsJsonAsync($"{UsersPath}/{user.Id}/password", new { newPassword = "kisa" });

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    // ---------- Yardımcılar ----------

    private sealed record UserRequest(string email, string password, string fullName, string role, int? customerId);

    private static UserRequest NewUser(string role, int? customerId = null) =>
        new($"Yeni-{Guid.NewGuid():N}@Katalog.Local", TestAuth.NewPassword(), "Yeni Kullanıcı", role, customerId);

    private static async Task<(UserDto User, string Password)> CreateViaApiAsync(HttpClient admin, string role)
    {
        var input = NewUser(role);
        var response = await admin.PostAsJsonAsync(UsersPath, input);
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        return ((await response.Content.ReadFromJsonAsync<UserDto>())!, input.password);
    }

    private static Task<HttpResponseMessage> PutPermissionAsync(HttpClient client, UserDto user, string role, bool? canChangeOrderStatus) =>
        client.PutAsJsonAsync($"{UsersPath}/{user.Id}", new
        {
            fullName = user.FullName,
            role,
            customerId = user.CustomerId,
            isActive = true,
            rowVersion = user.RowVersion,
            canChangeOrderStatus,
        });

    private static async Task<UserDto> GetUserAsync(HttpClient admin, int id) =>
        (await admin.GetFromJsonAsync<UserDto>($"{UsersPath}/{id}"))!;

    private static void ShouldHaveNoPermission(UserDto user)
    {
        user.CanChangeOrderStatus.Should().BeFalse();
        user.OrderStatusGrantedByName.Should().BeNull();
        user.OrderStatusGrantedAt.Should().BeNull();
    }

    private async Task ShouldKeepGrantAsync(HttpResponseMessage response, UserDto granted, int grantorId)
    {
        response.StatusCode.Should().Be(HttpStatusCode.OK);
        var user = (await response.Content.ReadFromJsonAsync<UserDto>())!;
        user.CanChangeOrderStatus.Should().BeTrue();
        user.OrderStatusGrantedByName.Should().Be(granted.OrderStatusGrantedByName);
        user.OrderStatusGrantedAt.Should().Be(granted.OrderStatusGrantedAt);
        (await GrantorInDbAsync(user.Id)).Should().Be(grantorId);
    }

    private static void ShouldRecordPermission(string? json, bool canChange, int? grantorId)
    {
        using var doc = JsonDocument.Parse(json!);
        doc.RootElement.GetProperty("CanChangeOrderStatus").GetBoolean().Should().Be(canChange);
        var grantor = doc.RootElement.GetProperty("OrderStatusGrantedByUserId");
        (grantor.ValueKind == JsonValueKind.Null ? (int?)null : grantor.GetInt32()).Should().Be(grantorId);
    }

    private async Task<AuditLog> LastAuditAsync(int userId, string action)
    {
        var entityId = userId.ToString(System.Globalization.CultureInfo.InvariantCulture);
        await using var scope = factory.Services.CreateAsyncScope();
        return await scope.ServiceProvider.GetRequiredService<AppDbContext>().AuditLogs
            .Where(a => a.Action == action && a.Entity == nameof(User) && a.EntityId == entityId)
            .OrderByDescending(a => a.Id)
            .FirstAsync();
    }

    private async Task<int?> GrantorInDbAsync(int userId)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await scope.ServiceProvider.GetRequiredService<AppDbContext>().Users
            .Where(u => u.Id == userId).Select(u => u.OrderStatusGrantedByUserId).SingleAsync();
    }

    private async Task<int> CustomerIdAsync(string code)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await scope.ServiceProvider.GetRequiredService<AppDbContext>().Customers
            .Where(c => c.Code == code).Select(c => c.Id).SingleAsync();
    }

    private async Task<int> SeedUserIdAsync(UserRole role)
    {
        var email = TestAuth.SeedEmail(role);
        await using var scope = factory.Services.CreateAsyncScope();
        return await scope.ServiceProvider.GetRequiredService<AppDbContext>().Users
            .Where(u => u.Email == email).Select(u => u.Id).SingleAsync();
    }
}
