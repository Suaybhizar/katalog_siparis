using System.Net;
using KatalogSiparis.Api.Hosting;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Users;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;

namespace KatalogSiparis.IntegrationTests;

/// <summary>Canlı ortam ayarları: proxy, genel istek sınırı, açılış denetimleri, ilk yönetici.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class HostingTests(ApiFactory factory)
{
    private const string IpPath = "/__test/ip";
    private const string ProxyIp = "10.1.1.1";
    private const string ClientIp = "203.0.113.7";

    [Theory]
    [InlineData(ProxyIp, ClientIp)]
    [InlineData("198.51.100.9", ProxyIp)] // Başlığı bilinmeyen bir adres yazdı: yok sayılır.
    [InlineData(null, ProxyIp)] // Ayar boş: özellik kapalı.
    public async Task Forwarded_ip_is_used_only_from_a_known_proxy(string? knownProxy, string expected)
    {
        await using var host = Host(b =>
        {
            if (knownProxy is not null)
            {
                b.UseSetting("Proxy:KnownProxies:0", knownProxy);
            }
            b.ConfigureTestServices(s => s.AddTransient<IStartupFilter, IpFilter>());
        });
        using var client = host.CreateClient();
        client.DefaultRequestHeaders.Add("X-Forwarded-For", ClientIp);

        (await client.GetStringAsync(IpPath)).Should().Be(expected);
    }

    [Fact]
    public async Task Every_endpoint_has_a_global_limit_per_user()
    {
        await using var host = Host(b => b.UseSetting("RateLimiting:Global:PermitLimit", "3"));
        // Giriş istekleri IP'nin, sonrakiler kullanıcının payından düşer.
        using var staff = await host.CreateClientAsAsync(factory, UserRole.Staff);
        using var admin = await host.CreateClientAsAsync(factory, UserRole.Admin);

        for (var i = 0; i < 3; i++)
        {
            (await staff.GetAsync("/api/v1/brands")).StatusCode.Should().Be(HttpStatusCode.OK);
        }

        (await staff.GetAsync("/api/v1/brands")).StatusCode.Should().Be(HttpStatusCode.TooManyRequests);
        (await admin.GetAsync("/api/v1/brands")).StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Theory]
    [InlineData("AllowedHosts", "*", ProductionChecks.AllowedHostsMessage)]
    [InlineData("AllowedHosts", "", ProductionChecks.AllowedHostsMessage)]
    [InlineData("Images:PublicBaseUrl", "", ProductionChecks.PublicBaseUrlMessage)]
    [InlineData("Images:PublicBaseUrl", "http://api.ornek.test", ProductionChecks.PublicBaseUrlMessage)]
    [InlineData("ConnectionStrings:Default", "Server=localhost;Database=K;Encrypt=False", ConnectionSecurity.EncryptMessage)]
    [InlineData("ConnectionStrings:Default", "Server=db.ornek.test;Database=K;TrustServerCertificate=True", ConnectionSecurity.CertificateMessage)]
    public async Task Production_does_not_start_with_unsafe_settings(string key, string value, string message)
    {
        await using var host = Host(b =>
        {
            ApiFactory.UseProduction(b);
            b.UseSetting(key, value);
        });

        var start = () => host.CreateClient();

        start.Should().Throw<OptionsValidationException>().WithMessage($"*{message}*");
    }

    [Fact]
    public async Task Api_does_not_start_without_a_connection_string()
    {
        await using var host = Host(b => b.UseSetting("ConnectionStrings:Default", ""));

        var start = () => host.CreateClient();

        start.Should().Throw<InvalidOperationException>().WithMessage("*ConnectionStrings:Default*");
    }

    [Fact]
    public async Task Production_sends_hsts_and_rejects_unknown_hosts()
    {
        await using var host = Host(ApiFactory.UseProduction);
        // HSTS localhost için gönderilmez; ayrı ad ile denenir.
        await using var named = host.WithWebHostBuilder(b => b.UseSetting("AllowedHosts", "api.ornek.test"));
        using var client = named.CreateClient(new WebApplicationFactoryClientOptions { BaseAddress = new Uri("https://api.ornek.test") });
        using var other = named.CreateClient(new WebApplicationFactoryClientOptions { BaseAddress = new Uri("https://kotu.test") });

        (await client.GetAsync("/health")).Headers.Contains("Strict-Transport-Security").Should().BeTrue();
        (await other.GetAsync("/health")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    [Fact]
    public async Task First_admin_is_created_once_and_can_log_in()
    {
        var connectionString = TestDatabase.ConnectionStringFor("FirstAdmin");
        await TestDatabase.DropAsync(connectionString);
        try
        {
            await using var host = Host(b =>
            {
                ApiFactory.UseProduction(b);
                b.UseSetting("ConnectionStrings:Default", connectionString);
                b.UseSetting("Database:MigrateAndSeedOnStartup", "true");
            });
            using var client = host.CreateClient(new WebApplicationFactoryClientOptions { BaseAddress = new Uri("https://localhost") });
            var password = TestAuth.NewPassword();
            await using var scope = host.Services.CreateAsyncScope();
            var service = scope.ServiceProvider.GetRequiredService<FirstAdminService>();

            await service.CreateAsync("ilk@ornek.test", "İlk Yönetici", password);
            var second = () => service.CreateAsync("ikinci@ornek.test", "İkinci", password);

            await second.Should().ThrowAsync<ConflictException>().WithMessage(FirstAdminService.AdminExistsMessage);
            (await client.LoginAsync("ilk@ornek.test", password)).User.Role.Should().Be(nameof(UserRole.Admin));
            await using var db = TestDatabase.Open(connectionString);
            (await db.AuditLogs.CountAsync(a => a.Action == UserService.CreatedAction)).Should().Be(1);
        }
        finally
        {
            await TestDatabase.DropAsync(connectionString);
        }
    }

    private WebApplicationFactory<Program> Host(Action<IWebHostBuilder> configure) =>
        factory.WithWebHostBuilder(b =>
        {
            b.UseSetting("Database:MigrateAndSeedOnStartup", "false");
            configure(b);
        });

    /// <summary>İsteği proxy adresinden gelmiş gibi başlatır ve uygulamanın gördüğü IP'yi döner.</summary>
    private sealed class IpFilter : IStartupFilter
    {
        public Action<IApplicationBuilder> Configure(Action<IApplicationBuilder> next) => app =>
        {
            app.Use((ctx, following) =>
            {
                ctx.Connection.RemoteIpAddress = IPAddress.Parse(ProxyIp);
                return following(ctx);
            });
            next(app);
            app.Map(IpPath, b => b.Run(ctx => ctx.Response.WriteAsync(ctx.Connection.RemoteIpAddress!.ToString())));
        };
    }
}
