using System.Globalization;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using KatalogSiparis.Application.Auth;
using KatalogSiparis.Application.Users;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>POST /api/v1/auth/password: kullanıcının kendi şifresi (D-061).</summary>
[Collection(ApiTestGroup.Name)]
public sealed class ChangePasswordTests(ApiFactory factory)
{
    private const string Path = "/api/v1/auth/password";

    [Theory]
    [InlineData(UserRole.Admin)]
    [InlineData(UserRole.SalesRep)]
    public async Task New_password_works_and_only_other_sessions_close(UserRole role)
    {
        var (user, password, current) = await SignInAsync(role);
        using var client = current;
        using var anonymous = factory.CreateClient();
        var other = await anonymous.LoginAsync(user.Email, password);
        var next = TestAuth.NewPassword();

        (await client.PostAsJsonAsync(Path, new ChangePasswordInput(password, next))).StatusCode.Should().Be(HttpStatusCode.NoContent);

        (await client.GetAsync(TestAuth.MePath)).StatusCode.Should().Be(HttpStatusCode.OK, "bu oturum açık kalır");
        anonymous.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", other.AccessToken);
        (await anonymous.GetAsync(TestAuth.MePath)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        anonymous.DefaultRequestHeaders.Authorization = null;
        (await anonymous.PostLoginAsync(user.Email, password)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await anonymous.PostLoginAsync(user.Email, next)).StatusCode.Should().Be(HttpStatusCode.OK);

        var id = user.Id.ToString(CultureInfo.InvariantCulture);
        var audit = await DbAsync(db => db.AuditLogs.SingleAsync(a => a.Action == AuthService.PasswordChangedAction && a.EntityId == id));
        audit.OldValues.Should().BeNull();
        audit.NewValues.Should().BeNull();
    }

    [Fact]
    public async Task Wrong_current_password_is_400_and_repeated_attempts_lock_the_account()
    {
        var (user, password, signedIn) = await SignInAsync(UserRole.Staff);
        using var client = signedIn;

        for (var i = 0; i < LockoutPolicy.Default.MaxFailedAttempts; i++)
        {
            await ShouldBeFieldErrorAsync(
                await client.PostAsJsonAsync(Path, new ChangePasswordInput("yanlis-sifre-123", TestAuth.NewPassword())),
                "CurrentPassword", AuthService.WrongCurrentPasswordMessage);
        }

        // Artık doğru şifre de kabul edilmez; kaba kuvvetle bulunamaz.
        await ShouldBeFieldErrorAsync(
            await client.PostAsJsonAsync(Path, new ChangePasswordInput(password, TestAuth.NewPassword())),
            "CurrentPassword", AuthService.WrongCurrentPasswordMessage);
        (await DbAsync(db => db.Users.Where(u => u.Id == user.Id).Select(u => u.LockoutEnd).SingleAsync())).Should().NotBeNull();
    }

    [Fact]
    public async Task Weak_same_or_email_based_password_is_400()
    {
        var (user, password, signedIn) = await SignInAsync(UserRole.Staff);
        using var client = signedIn;

        await ShouldBeFieldErrorAsync(await client.PostAsJsonAsync(Path, new ChangePasswordInput(password, "password123")),
            "NewPassword", PasswordPolicy.TooCommonMessage);
        await ShouldBeFieldErrorAsync(await client.PostAsJsonAsync(Path, new ChangePasswordInput(password, password)),
            "NewPassword", "Yeni şifre mevcut şifreden farklı olmalıdır.");
        await ShouldBeFieldErrorAsync(
            await client.PostAsJsonAsync(Path, new ChangePasswordInput(password, user.Email.Split('@')[0] + "!")),
            "NewPassword", PasswordPolicy.ContainsEmailMessage);
        (await client.PostAsJsonAsync(Path, new { })).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    [Fact]
    public async Task Without_token_returns_401()
    {
        using var client = factory.CreateClient();

        (await client.PostAsJsonAsync(Path, new ChangePasswordInput("x", "y"))).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task Attempts_are_rate_limited()
    {
        await using var host = factory.WithWebHostBuilder(b =>
        {
            b.UseSetting("Database:MigrateAndSeedOnStartup", "false");
            b.UseSetting("RateLimiting:Login:PermitLimit", "2");
        });
        var (_, _, signedIn) = await SignInAsync(UserRole.Staff);
        using var original = signedIn;
        using var client = host.CreateClient();
        client.DefaultRequestHeaders.Authorization = original.DefaultRequestHeaders.Authorization;

        for (var i = 0; i < 2; i++)
        {
            (await client.PostAsJsonAsync(Path, new { })).StatusCode.Should().Be(HttpStatusCode.BadRequest);
        }
        (await client.PostAsJsonAsync(Path, new { })).StatusCode.Should().Be(HttpStatusCode.TooManyRequests);
    }

    [Fact]
    public async Task Old_iteration_hash_is_renewed_at_login()
    {
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password);
        var old = new PasswordHasher<User>().HashPassword(user, password);
        await DbAsync(db => db.Users.Where(u => u.Id == user.Id).ExecuteUpdateAsync(s => s.SetProperty(u => u.PasswordHash, old)));
        using var client = factory.CreateClient();

        await client.LoginAsync(user.Email, password);

        (await DbAsync(db => db.Users.Where(u => u.Id == user.Id).Select(u => u.PasswordHash).SingleAsync())).Should().NotBe(old);
        await client.LoginAsync(user.Email, password);
    }

    private async Task<(User User, string Password, HttpClient Client)> SignInAsync(UserRole role)
    {
        var password = TestAuth.NewPassword();
        var user = await factory.CreateUserAsync(password, role);
        var client = factory.CreateClient();
        var auth = await client.LoginAsync(user.Email, password);
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", auth.AccessToken);
        return (user, password, client);
    }

    private static async Task ShouldBeFieldErrorAsync(HttpResponseMessage response, string field, string message)
    {
        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await response.Content.ReadFromJsonAsync<HttpValidationProblemDetails>())!.Errors[field].Should().Contain(message);
    }

    private async Task<T> DbAsync<T>(Func<AppDbContext, Task<T>> run)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await run(scope.ServiceProvider.GetRequiredService<AppDbContext>());
    }
}
