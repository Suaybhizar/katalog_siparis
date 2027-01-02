using System.Globalization;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using KatalogSiparis.Application.Auth;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Time.Testing;

namespace KatalogSiparis.IntegrationTests;

/// <summary>Giriş, hesap kilidi, refresh token rotasyonu, çıkış (D-025).</summary>
[Collection(ApiTestGroup.Name)]
public sealed class AuthTests(ApiFactory factory)
{
    // ---------- Giriş ----------

    [Fact]
    public async Task Login_returns_tokens_and_user_and_access_token_opens_me()
    {
        using var client = factory.CreateClient();

        var auth = await client.LoginAsync(TestAuth.SeedEmail(UserRole.Admin), factory.AdminPassword);

        auth.User.Role.Should().Be("Admin");
        auth.User.Email.Should().Be(TestAuth.SeedEmail(UserRole.Admin));
        auth.AccessTokenExpiresAt.Should().BeCloseTo(DateTime.UtcNow.AddMinutes(15), TimeSpan.FromMinutes(1));
        auth.RefreshTokenExpiresAt.Should().BeAfter(DateTime.UtcNow.AddDays(13));

        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", auth.AccessToken);
        var me = await client.GetFromJsonAsync<UserSummary>(TestAuth.MePath);
        me!.Id.Should().Be(auth.User.Id);
    }

    [Fact]
    public async Task Login_response_does_not_leak_password_hash_and_refresh_token_is_stored_hashed()
    {
        using var client = factory.CreateClient();
        var response = await client.PostLoginAsync(TestAuth.SeedEmail(UserRole.Staff), factory.UserPassword);
        var json = await response.Content.ReadAsStringAsync();
        var auth = (await response.Content.ReadFromJsonAsync<AuthResult>())!;

        json.Should().NotContainEquivalentOf("passwordHash").And.NotContainEquivalentOf("failedLoginCount");
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        (await db.RefreshTokens.AnyAsync(t => t.TokenHash == auth.RefreshToken)).Should().BeFalse("düz token saklanmamalı");
        var hash = scope.ServiceProvider.GetRequiredService<ITokenService>().HashRefreshToken(auth.RefreshToken);
        (await db.RefreshTokens.CountAsync(t => t.TokenHash == hash)).Should().Be(1);
    }

    [Fact]
    public async Task Email_is_case_insensitive_and_trimmed()
    {
        using var client = factory.CreateClient();

        var response = await client.PostLoginAsync("  PERSONEL@Katalog.Local ", factory.UserPassword);

        response.StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Wrong_password_and_unknown_email_get_the_same_401()
    {
        using var client = factory.CreateClient();

        var wrongPassword = await client.PostLoginAsync(TestAuth.SeedEmail(UserRole.SalesRep), "yanlis-sifre-123");
        var unknownEmail = await client.PostLoginAsync("kimse@katalog.local", "yanlis-sifre-123");

        foreach (var response in new[] { wrongPassword, unknownEmail })
        {
            response.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
            var problem = await response.Content.ReadFromJsonAsync<ProblemDetails>();
            problem!.Title.Should().Be(AuthService.InvalidCredentialsMessage);
        }
    }

    [Fact]
    public async Task Unknown_email_is_audited_without_the_address()
    {
        using var client = factory.CreateClient();
        async Task<int> CountAsync()
        {
            await using var scope = factory.Services.CreateAsyncScope();
            return await scope.ServiceProvider.GetRequiredService<AppDbContext>().AuditLogs.CountAsync(a =>
                a.Action == AuthService.UnknownEmailAction && a.UserId == null && a.EntityId == null && a.NewValues == null);
        }
        var before = await CountAsync();

        await client.PostLoginAsync("kimse@katalog.local", "yanlis-sifre-123");

        (await CountAsync()).Should().Be(before + 1);
    }

    [Fact]
    public async Task Empty_fields_return_400_with_turkish_field_errors()
    {
        using var client = factory.CreateClient();

        var response = await client.PostAsJsonAsync(TestAuth.LoginPath, new { email = "", password = (string?)null });

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        var problem = await response.Content.ReadFromJsonAsync<HttpValidationProblemDetails>();
        problem!.Errors.Should().ContainKey("Email").WhoseValue.Should().Contain("E-posta zorunludur.");
        problem.Errors.Should().ContainKey("Password").WhoseValue.Should().Contain("Şifre zorunludur.");
    }

    [Fact]
    public async Task Inactive_user_cannot_log_in()
    {
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password, isActive: false);
        using var client = factory.CreateClient();

        var response = await client.PostLoginAsync(user.Email, password);

        response.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await response.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be(AuthService.InvalidCredentialsMessage);
    }

    // ---------- Hesap kilidi ----------

    [Fact]
    public async Task Five_failures_lock_the_account_even_for_the_right_password_until_lockout_ends()
    {
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        using var client = factory.CreateClient();

        for (var i = 0; i < LockoutPolicy.Default.MaxFailedAttempts; i++)
        {
            (await client.PostLoginAsync(user.Email, "yanlis-sifre-123")).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        }

        var whileLocked = await client.PostLoginAsync(user.Email, password);
        whileLocked.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await whileLocked.Content.ReadFromJsonAsync<ProblemDetails>())!.Title
            .Should().Be(AuthService.InvalidCredentialsMessage, "kilitli olduğu söylenmez");

        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var stored = await db.Users.AsNoTracking().SingleAsync(u => u.Id == user.Id);
            stored.LockoutEnd.Should().BeCloseTo(DateTime.UtcNow.AddMinutes(15), TimeSpan.FromMinutes(1));
            var actions = await db.AuditLogs.Where(a => a.Entity == nameof(User) && a.EntityId == Id(user))
                .Select(a => a.Action).ToListAsync();
            actions.Should().Contain(AuthService.LockedOutAction);
            actions.Count(a => a == AuthService.FailedLoginAction).Should().Be(LockoutPolicy.Default.MaxFailedAttempts - 1);

            // Kilit süresi geçmiş gibi.
            await db.Users.Where(u => u.Id == user.Id)
                .ExecuteUpdateAsync(s => s.SetProperty(u => u.LockoutEnd, DateTime.UtcNow.AddSeconds(-1)));
        }

        (await client.PostLoginAsync(user.Email, password)).StatusCode.Should().Be(HttpStatusCode.OK);

        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var stored = await scope.ServiceProvider.GetRequiredService<AppDbContext>().Users.AsNoTracking().SingleAsync(u => u.Id == user.Id);
            stored.FailedLoginCount.Should().Be(0);
            stored.LockoutEnd.Should().BeNull();
        }
    }

    [Fact]
    public async Task Successful_login_resets_failure_counter()
    {
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        using var client = factory.CreateClient();

        for (var i = 0; i < LockoutPolicy.Default.MaxFailedAttempts - 1; i++)
        {
            await client.PostLoginAsync(user.Email, "yanlis-sifre-123");
        }
        (await client.PostLoginAsync(user.Email, password)).StatusCode.Should().Be(HttpStatusCode.OK);
        (await client.PostLoginAsync(user.Email, "yanlis-sifre-123")).StatusCode.Should().Be(HttpStatusCode.Unauthorized);

        (await client.PostLoginAsync(user.Email, password)).StatusCode.Should().Be(HttpStatusCode.OK, "sayaç sıfırlandığı için kilitlenmemeli");
    }

    // ---------- Refresh token ----------

    [Fact]
    public async Task Refresh_rotates_the_token_and_reuse_of_old_token_revokes_the_whole_session()
    {
        var time = new FakeTimeProvider(DateTimeOffset.UtcNow);
        await using var host = WithClock(time);
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        using var client = host.CreateClient();
        var first = await client.LoginAsync(user.Email, password);

        var refreshed = await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(first.RefreshToken));
        refreshed.StatusCode.Should().Be(HttpStatusCode.OK);
        var second = (await refreshed.Content.ReadFromJsonAsync<AuthResult>())!;
        second.RefreshToken.Should().NotBe(first.RefreshToken);
        second.AccessToken.Should().NotBe(first.AccessToken);

        // Eski token tolerans süresinden sonra tekrar: çalınmış sayılır (D-029).
        time.Advance(AuthService.RefreshReuseGracePeriod + TimeSpan.FromSeconds(1));
        var reuse = await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(first.RefreshToken));
        reuse.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await reuse.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be(AuthService.SessionExpiredMessage);

        var afterReuse = await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(second.RefreshToken));
        afterReuse.StatusCode.Should().Be(HttpStatusCode.Unauthorized, "yeni token da iptal edilmiş olmalı");

        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        (await db.RefreshTokens.AnyAsync(t => t.UserId == user.Id && t.RevokedAt == null)).Should().BeFalse();
        (await db.AuditLogs.AnyAsync(a => a.Action == AuthService.TokenReuseAction && a.EntityId == Id(user))).Should().BeTrue();
    }

    [Theory]
    [InlineData(0)]
    [InlineData(10)]
    [InlineData(30)] // sınır: tam 30 sn hâlâ tolerans içinde
    public async Task Reuse_within_grace_period_returns_401_but_keeps_the_session(int secondsLater)
    {
        var time = new FakeTimeProvider(DateTimeOffset.UtcNow);
        await using var host = WithClock(time);
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        using var client = host.CreateClient();
        var first = await client.LoginAsync(user.Email, password);
        var second = await RefreshAsync(client, first.RefreshToken);

        // Başka sekme aynı eski token'la yeniliyor.
        time.Advance(TimeSpan.FromSeconds(secondsLater));
        var reuse = await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(first.RefreshToken));
        reuse.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await reuse.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be(AuthService.SessionExpiredMessage);

        // Oturum açık kalır: yeni token yenilenebilir.
        var third = await RefreshAsync(client, second.RefreshToken);
        third.RefreshToken.Should().NotBe(second.RefreshToken);

        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        (await db.RefreshTokens.CountAsync(t => t.UserId == user.Id && t.RevokedAt == null)).Should().Be(1);
        (await db.AuditLogs.AnyAsync(a => a.Action == AuthService.TokenReuseAction && a.EntityId == Id(user)))
            .Should().BeFalse("tolerans içindeki tekrar çalınma sayılmaz");
    }

    [Fact]
    public async Task Reuse_after_grace_period_revokes_all_sessions_including_other_devices()
    {
        var time = new FakeTimeProvider(DateTimeOffset.UtcNow);
        await using var host = WithClock(time);
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        using var client = host.CreateClient();
        var phone = await client.LoginAsync(user.Email, password);
        var web = await client.LoginAsync(user.Email, password);
        var webNext = await RefreshAsync(client, web.RefreshToken);

        time.Advance(TimeSpan.FromSeconds(31));
        (await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(web.RefreshToken)))
            .StatusCode.Should().Be(HttpStatusCode.Unauthorized);

        (await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(webNext.RefreshToken)))
            .StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(phone.RefreshToken)))
            .StatusCode.Should().Be(HttpStatusCode.Unauthorized, "diğer cihazın oturumu da kapanmalı");

        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        (await db.RefreshTokens.AnyAsync(t => t.UserId == user.Id && t.RevokedAt == null)).Should().BeFalse();
        (await db.AuditLogs.AnyAsync(a => a.Action == AuthService.TokenReuseAction && a.EntityId == Id(user))).Should().BeTrue();
    }

    [Fact]
    public async Task Concurrent_refreshes_with_the_same_token_succeed_only_once()
    {
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        using var client = factory.CreateClient();
        var auth = await client.LoginAsync(user.Email, password);

        var responses = await Task.WhenAll(Enumerable.Range(0, 5).Select(_ =>
            client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(auth.RefreshToken))));

        responses.Count(r => r.StatusCode == HttpStatusCode.OK).Should().Be(1);
        responses.Count(r => r.StatusCode == HttpStatusCode.Unauthorized).Should().Be(4);

        // Kaybedenler oturumu kapatmamalı: kazananın token'ı çalışır (D-029).
        var winner = (await responses.Single(r => r.StatusCode == HttpStatusCode.OK).Content.ReadFromJsonAsync<AuthResult>())!;
        (await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(winner.RefreshToken)))
            .StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Expired_or_unknown_refresh_token_is_rejected()
    {
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        using var client = factory.CreateClient();
        var auth = await client.LoginAsync(user.Email, password);
        await using (var scope = factory.Services.CreateAsyncScope())
        {
            await scope.ServiceProvider.GetRequiredService<AppDbContext>().RefreshTokens
                .Where(t => t.UserId == user.Id)
                .ExecuteUpdateAsync(s => s.SetProperty(t => t.ExpiresAt, DateTime.UtcNow.AddMinutes(-1)));
        }

        (await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(auth.RefreshToken)))
            .StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput("uydurma-token")))
            .StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task Login_deletes_only_long_expired_refresh_tokens_of_that_user()
    {
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        var other = await factory.CreateUserAsync(password);
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        RefreshToken Token(int userId, int expiredDaysAgo) =>
            new() { UserId = userId, TokenHash = Guid.NewGuid().ToString("N"), ExpiresAt = DateTime.UtcNow.AddDays(-expiredDaysAgo) };
        var old = Token(user.Id, 31);
        var recent = Token(user.Id, 29);
        var others = Token(other.Id, 31);
        db.RefreshTokens.AddRange(old, recent, others);
        await db.SaveChangesAsync();

        using var client = factory.CreateClient();
        await client.LoginAsync(user.Email, password);

        var left = await db.RefreshTokens.AsNoTracking()
            .Where(t => t.UserId == user.Id || t.UserId == other.Id).Select(t => t.TokenHash).ToListAsync();
        left.Should().Contain([recent.TokenHash, others.TokenHash]).And.NotContain(old.TokenHash).And.HaveCount(3);
    }

    [Fact]
    public async Task Deactivated_user_cannot_refresh_or_use_me()
    {
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        using var client = factory.CreateClient();
        var auth = await client.LoginAsync(user.Email, password);
        await using (var scope = factory.Services.CreateAsyncScope())
        {
            await scope.ServiceProvider.GetRequiredService<AppDbContext>().Users
                .Where(u => u.Id == user.Id).ExecuteUpdateAsync(s => s.SetProperty(u => u.IsActive, false));
        }

        (await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(auth.RefreshToken)))
            .StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", auth.AccessToken);
        (await client.GetAsync(TestAuth.MePath)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task Logout_revokes_refresh_token_and_unknown_token_is_silently_accepted()
    {
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        using var client = factory.CreateClient();
        var auth = await client.LoginAsync(user.Email, password);

        (await client.PostAsJsonAsync(TestAuth.LogoutPath, new RefreshInput(auth.RefreshToken)))
            .StatusCode.Should().Be(HttpStatusCode.NoContent);
        (await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(auth.RefreshToken)))
            .StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await client.PostAsJsonAsync(TestAuth.LogoutPath, new RefreshInput("uydurma-token")))
            .StatusCode.Should().Be(HttpStatusCode.NoContent);

        await using var scope = factory.Services.CreateAsyncScope();
        (await scope.ServiceProvider.GetRequiredService<AppDbContext>().AuditLogs
            .AnyAsync(a => a.Action == AuthService.TokenReuseAction && a.EntityId == Id(user)))
            .Should().BeFalse("çıkışla iptal edilen token tekrar gelmesi çalınma sayılmaz");
    }

    // ---------- Access token ----------

    [Theory]
    [InlineData(null)]
    [InlineData("uydurma.jwt.degeri")]
    public async Task Me_without_valid_token_returns_401_problem_details(string? token)
    {
        using var client = factory.CreateClient();
        if (token is not null)
        {
            client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
        }

        var response = await client.GetAsync(TestAuth.MePath);

        response.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await response.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be("Oturum açmanız gerekiyor.");
    }

    [Fact]
    public async Task Access_token_expires_after_15_minutes()
    {
        var time = new FakeTimeProvider(DateTimeOffset.UtcNow);
        await using var host = factory.WithWebHostBuilder(b =>
        {
            b.UseSetting("Database:MigrateAndSeedOnStartup", "false");
            b.ConfigureTestServices(s => s.AddSingleton<TimeProvider>(time));
        });
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        using var client = host.CreateClient();
        var auth = await client.LoginAsync(user.Email, password);
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", auth.AccessToken);

        time.Advance(TimeSpan.FromMinutes(14));
        (await client.GetAsync(TestAuth.MePath)).StatusCode.Should().Be(HttpStatusCode.OK);

        time.Advance(TimeSpan.FromMinutes(2));
        (await client.GetAsync(TestAuth.MePath)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    // ---------- Oturum denetimi (D-060) ----------

    [Theory]
    [InlineData("logout")]
    [InlineData("deactivate")]
    [InlineData("role")]
    [InlineData("reset")]
    public async Task Access_token_stops_working_as_soon_as_the_session_ends(string how)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        using var client = factory.CreateClient();
        var auth = await client.LoginAsync(user.Email, password);
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", auth.AccessToken);
        (await client.GetAsync("/api/v1/brands")).StatusCode.Should().Be(HttpStatusCode.OK);

        var response = how switch
        {
            "logout" => await client.PostAsJsonAsync(TestAuth.LogoutPath, new RefreshInput(auth.RefreshToken)),
            "reset" => await admin.PostAsJsonAsync($"/api/v1/users/{user.Id}/password", new { newPassword = TestAuth.NewPassword() }),
            _ => await admin.PutAsJsonAsync($"/api/v1/users/{user.Id}", new
            {
                fullName = user.FullName,
                role = how == "role" ? "SalesRep" : "Staff",
                isActive = how != "deactivate",
                rowVersion = user.RowVersion,
            }),
        };
        response.IsSuccessStatusCode.Should().BeTrue();

        (await client.GetAsync("/api/v1/brands")).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task Logout_closes_only_that_session_even_with_a_just_rotated_token()
    {
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        using var client = factory.CreateClient();
        var web = await client.LoginAsync(user.Email, password);
        var phone = await client.LoginAsync(user.Email, password);
        var rotated = await RefreshAsync(client, web.RefreshToken);

        await client.PostAsJsonAsync(TestAuth.LogoutPath, new RefreshInput(web.RefreshToken));

        (await MeAsync(client, rotated.AccessToken)).Should().Be(HttpStatusCode.Unauthorized);
        (await MeAsync(client, phone.AccessToken)).Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Access_token_from_before_the_refresh_keeps_working()
    {
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        using var client = factory.CreateClient();
        var first = await client.LoginAsync(user.Email, password);
        var second = await RefreshAsync(client, first.RefreshToken);

        // Diğer sekmenin yoldaki istekleri eski token'la gelebilir.
        (await MeAsync(client, first.AccessToken)).Should().Be(HttpStatusCode.OK);
        (await MeAsync(client, second.AccessToken)).Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Session_ends_30_days_after_login_even_if_it_is_refreshed()
    {
        var time = new FakeTimeProvider(DateTimeOffset.UtcNow);
        await using var host = WithClock(time);
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        using var client = host.CreateClient();
        var started = time.GetUtcNow().UtcDateTime;
        var auth = await client.LoginAsync(user.Email, password);

        for (var i = 0; i < 2; i++)
        {
            time.Advance(TimeSpan.FromDays(13));
            auth = await RefreshAsync(client, auth.RefreshToken);
        }
        auth.RefreshTokenExpiresAt.Should().BeCloseTo(started.AddDays(30), TimeSpan.FromMinutes(1));

        time.Advance(TimeSpan.FromDays(5));
        (await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(auth.RefreshToken)))
            .StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task Failed_logins_by_someone_else_do_not_close_an_open_session()
    {
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        using var client = factory.CreateClient();
        var auth = await client.LoginAsync(user.Email, password);
        for (var i = 0; i < LockoutPolicy.Default.MaxFailedAttempts; i++)
        {
            await client.PostLoginAsync(user.Email, "yanlis-sifre-123");
        }

        await RefreshAsync(client, auth.RefreshToken);
    }

    // ---------- Rate limiting ----------

    [Fact]
    public async Task Login_is_rate_limited()
    {
        await using var host = factory.WithWebHostBuilder(b =>
        {
            b.UseSetting("Database:MigrateAndSeedOnStartup", "false");
            b.UseSetting("RateLimiting:Login:PermitLimit", "3");
        });
        using var client = host.CreateClient();

        for (var i = 0; i < 3; i++)
        {
            (await client.PostLoginAsync("kimse@katalog.local", "yanlis-sifre-123")).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        }
        var limited = await client.PostLoginAsync("kimse@katalog.local", "yanlis-sifre-123");

        limited.StatusCode.Should().Be(HttpStatusCode.TooManyRequests);
        limited.Headers.RetryAfter.Should().NotBeNull();
        (await limited.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().StartWith("Çok fazla deneme");
    }

    private WebApplicationFactory<Program> WithClock(FakeTimeProvider time) =>
        factory.WithWebHostBuilder(b =>
        {
            b.UseSetting("Database:MigrateAndSeedOnStartup", "false");
            b.ConfigureTestServices(s => s.AddSingleton<TimeProvider>(time));
        });

    private static async Task<AuthResult> RefreshAsync(HttpClient client, string refreshToken)
    {
        var response = await client.PostAsJsonAsync(TestAuth.RefreshPath, new RefreshInput(refreshToken));
        response.StatusCode.Should().Be(HttpStatusCode.OK);
        return (await response.Content.ReadFromJsonAsync<AuthResult>())!;
    }

    private static async Task<HttpStatusCode> MeAsync(HttpClient client, string accessToken)
    {
        using var request = new HttpRequestMessage(HttpMethod.Get, TestAuth.MePath);
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);
        return (await client.SendAsync(request)).StatusCode;
    }

    private static string Id(User user) => user.Id.ToString(CultureInfo.InvariantCulture);
}
