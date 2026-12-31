using System.Net.Http.Headers;
using System.Net.Http.Json;
using KatalogSiparis.Application.Auth;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using KatalogSiparis.Infrastructure.Persistence.Seed;
using Microsoft.EntityFrameworkCore;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>Testlerde giriş ve kullanıcı oluşturma yardımcıları.</summary>
internal static class TestAuth
{
    public const string LoginPath = "/api/v1/auth/login";
    public const string RefreshPath = "/api/v1/auth/refresh";
    public const string LogoutPath = "/api/v1/auth/logout";
    public const string MePath = "/api/v1/auth/me";

    public static string SeedEmail(UserRole role) => SeedData.Users.Single(u => u.Role == role).Email;

    public static string SeedPassword(this ApiFactory factory, UserRole role) =>
        role == UserRole.Admin ? factory.AdminPassword : factory.UserPassword;

    public static Task<HttpResponseMessage> PostLoginAsync(this HttpClient client, string email, string password) =>
        client.PostAsJsonAsync(LoginPath, new LoginInput(email, password));

    public static async Task<AuthResult> LoginAsync(this HttpClient client, string email, string password)
    {
        var response = await client.PostLoginAsync(email, password);
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<AuthResult>())!;
    }

    /// <summary>Seed kullanıcısıyla giriş yapmış istemci.</summary>
    public static async Task<HttpClient> CreateClientAsAsync<T>(this WebApplicationFactory<T> factory, ApiFactory root, UserRole role)
        where T : class
    {
        var client = factory.CreateClient();
        var auth = await client.LoginAsync(SeedEmail(role), root.SeedPassword(role));
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", auth.AccessToken);
        return client;
    }

    public static Task<HttpClient> CreateClientAsAsync(this ApiFactory factory, UserRole role) =>
        factory.CreateClientAsAsync(factory, role);

    /// <summary>
    /// Doğrudan veritabanına, testin kendi kullanıcısı (seed kullanıcılarının sayaçları ve izinleri bozulmasın).
    /// <paramref name="canChangeOrderStatus"/> verilirse sipariş durumu iznini seed Admin vermiş olur.
    /// </summary>
    public static async Task<User> CreateUserAsync(this ApiFactory factory, string password, UserRole role = UserRole.Staff,
        bool isActive = true, bool canChangeOrderStatus = false)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var user = new User
        {
            Email = $"test-{Guid.NewGuid():N}@katalog.local",
            FullName = "Test Kullanıcı",
            Role = role,
            IsActive = isActive,
            PasswordHash = scope.ServiceProvider.GetRequiredService<IPasswordHasher>().Hash(password),
        };
        if (canChangeOrderStatus)
        {
            var adminEmail = SeedEmail(UserRole.Admin);
            var adminId = await db.Users.Where(u => u.Email == adminEmail).Select(u => u.Id).SingleAsync();
            user.GrantOrderStatus(adminId, DateTime.UtcNow);
        }
        db.Users.Add(user);
        await db.SaveChangesAsync();
        return user;
    }

    /// <summary>Testin kendi kullanıcısını açar ve onunla giriş yapmış istemciyi döner.</summary>
    public static async Task<(User User, HttpClient Client)> CreateSignedInUserAsync(
        this ApiFactory factory, UserRole role, bool canChangeOrderStatus = false)
    {
        var password = NewPassword();
        var user = await factory.CreateUserAsync(password, role, canChangeOrderStatus: canChangeOrderStatus);
        var client = factory.CreateClient();
        var auth = await client.LoginAsync(user.Email, password);
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", auth.AccessToken);
        return (user, client);
    }

    public static string NewPassword() => "Pw1!" + Guid.NewGuid().ToString("N");
}
