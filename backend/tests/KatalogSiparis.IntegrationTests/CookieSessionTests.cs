using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using KatalogSiparis.Api.Auth;
using KatalogSiparis.Application.Auth;
using KatalogSiparis.Api.Hosting;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;

namespace KatalogSiparis.IntegrationTests;

/// <summary>Web oturumu: refresh token yalnızca HttpOnly çerezde (D-054). Ayrıca API'den web sunumu ve CSP.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class CookieSessionTests(ApiFactory factory)
{
    private const string AppOrigin = "http://localhost:5555"; // geliştirmede izinli
    private const string ForeignOrigin = "https://kotu.test";

    [Fact]
    public async Task Login_puts_refresh_token_only_in_a_protected_cookie()
    {
        await using var production = Production();
        using var client = Client(production);

        var response = await LoginAsync(client, "https://localhost");

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        var body = await response.Content.ReadAsStringAsync();
        var token = CookieValue(response);
        body.Should().Contain("accessToken").And.NotContain("refreshToken\"").And.NotContain(token);
        SetCookie(response).Should().StartWith(RefreshCookie.Name + "=")
            .And.Contain("httponly").And.Contain("secure").And.Contain("samesite=strict").And.Contain("path=/api/v1/auth")
            .And.Contain("expires=");
        response.Headers.CacheControl!.NoStore.Should().BeTrue();
    }

    [Fact]
    public async Task Cookie_refresh_rotates_and_logout_deletes_the_cookie()
    {
        using var client = Client(factory);
        var first = CookieValue(await LoginAsync(client));

        var refreshed = await PostAsync(client, TestAuth.RefreshPath, first);
        var second = CookieValue(refreshed);
        refreshed.StatusCode.Should().Be(HttpStatusCode.OK);
        second.Should().NotBe(first);
        (await refreshed.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("user").GetProperty("email").GetString()
            .Should().Be("personel@katalog.local");

        // Başka sekme eski çerezle gelirse 401 alır ama tarayıcıdaki yeni çerez silinmez.
        var late = await PostAsync(client, TestAuth.RefreshPath, first);
        late.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        late.Headers.Contains("Set-Cookie").Should().BeFalse();

        var logout = await PostAsync(client, TestAuth.LogoutPath, second);
        logout.StatusCode.Should().Be(HttpStatusCode.NoContent);
        SetCookie(logout).Should().StartWith(RefreshCookie.Name + "=;").And.Contain("path=/api/v1/auth");
        (await PostAsync(client, TestAuth.RefreshPath, second)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await PostAsync(client, TestAuth.RefreshPath, null)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Theory]
    [InlineData(ForeignOrigin)]
    [InlineData("null")]
    [InlineData(null)]
    public async Task Cookie_is_not_accepted_from_another_origin(string? origin)
    {
        using var client = Client(factory);
        var token = CookieValue(await LoginAsync(client));

        (await PostAsync(client, TestAuth.RefreshPath, token, origin)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await PostAsync(client, TestAuth.LogoutPath, token, origin)).StatusCode.Should().Be(HttpStatusCode.Forbidden);

        // Reddedilen istek oturumu bozmadı.
        (await PostAsync(client, TestAuth.RefreshPath, token)).StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Cookie_without_the_mode_header_is_ignored()
    {
        using var client = Client(factory);
        var token = CookieValue(await LoginAsync(client));
        using var request = new HttpRequestMessage(HttpMethod.Post, TestAuth.RefreshPath) { Content = JsonContent.Create(new { }) };
        request.Headers.Add("Cookie", $"{RefreshCookie.Name}={token}");
        request.Headers.Add("Origin", AppOrigin);

        (await client.SendAsync(request)).StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await PostAsync(client, TestAuth.RefreshPath, token)).StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Cookie_does_not_open_other_endpoints()
    {
        using var client = Client(factory);
        var token = CookieValue(await LoginAsync(client));
        using var request = new HttpRequestMessage(HttpMethod.Get, TestAuth.MePath);
        request.Headers.Add("Cookie", $"{RefreshCookie.Name}={token}");
        request.Headers.Add(RefreshCookie.ModeHeader, RefreshCookie.CookieMode);
        request.Headers.Add("Origin", AppOrigin);

        (await client.SendAsync(request)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Theory]
    [InlineData("https://app.ornek.test", true)]
    [InlineData(ForeignOrigin, false)]
    [InlineData("http://localhost:5555", false)] // Geliştirme kolaylığı üretimde yok.
    public async Task Production_cors_allows_credentials_only_for_listed_origins(string origin, bool allowed)
    {
        await using var production = Production(b => b.UseSetting("Cors:AllowedOrigins:0", "https://app.ornek.test"));
        using var client = Client(production);
        using var request = new HttpRequestMessage(HttpMethod.Options, TestAuth.RefreshPath);
        request.Headers.Add("Origin", origin);
        request.Headers.Add("Access-Control-Request-Method", "POST");
        request.Headers.Add("Access-Control-Request-Headers", RefreshCookie.ModeHeader);

        var response = await client.SendAsync(request);

        response.Headers.Contains("Access-Control-Allow-Origin").Should().Be(allowed);
        response.Headers.Contains("Access-Control-Allow-Credentials").Should().Be(allowed);
        (await LoginAsync(client, origin)).StatusCode.Should().Be(allowed ? HttpStatusCode.OK : HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task Web_app_is_served_with_its_own_csp_and_api_keeps_the_strict_one()
    {
        var root = Directory.CreateTempSubdirectory("katalog-web-");
        try
        {
            await File.WriteAllTextAsync(Path.Combine(root.FullName, "index.html"), "<html>uygulama</html>");
            await using var host = Production(b => b.UseSetting("Web:RootPath", root.FullName));
            using var client = Client(host);

            var page = await client.GetAsync("/");
            var api = await client.GetAsync("/api/v1/brands");

            (await page.Content.ReadAsStringAsync()).Should().Contain("uygulama");
            Csp(page).Should().Be(WebAppSetup.ContentSecurityPolicy);
            page.Headers.CacheControl!.NoCache.Should().BeTrue();
            page.Headers.GetValues("X-Content-Type-Options").Should().Equal("nosniff");
            Csp(api).Should().Be("default-src 'none'; frame-ancestors 'none'");
            (await client.GetAsync("/../appsettings.json")).StatusCode.Should().Be(HttpStatusCode.NotFound);
        }
        finally
        {
            root.Delete(recursive: true);
        }
    }

    private static string Csp(HttpResponseMessage response) => response.Headers.GetValues("Content-Security-Policy").Single();

    private WebApplicationFactory<Program> Production(Action<IWebHostBuilder>? configure = null) =>
        factory.WithWebHostBuilder(b =>
        {
            ApiFactory.UseProduction(b);
            b.UseSetting("Database:MigrateAndSeedOnStartup", "false");
            configure?.Invoke(b);
        });

    // Çerezler elle taşınır: test hangi çerezin gittiğini kendisi belirler.
    private static HttpClient Client(WebApplicationFactory<Program> host) =>
        host.CreateClient(new WebApplicationFactoryClientOptions { HandleCookies = false, BaseAddress = new Uri("https://localhost") });

    private Task<HttpResponseMessage> LoginAsync(HttpClient client, string origin = AppOrigin) =>
        SendAsync(client, TestAuth.LoginPath, new LoginInput("personel@katalog.local", factory.UserPassword), null, origin);

    private static Task<HttpResponseMessage> PostAsync(HttpClient client, string path, string? cookie, string? origin = AppOrigin) =>
        SendAsync(client, path, new { }, cookie, origin);

    private static async Task<HttpResponseMessage> SendAsync(HttpClient client, string path, object body, string? cookie, string? origin)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, path) { Content = JsonContent.Create(body) };
        request.Headers.Add(RefreshCookie.ModeHeader, RefreshCookie.CookieMode);
        if (origin is not null)
        {
            request.Headers.Add("Origin", origin);
        }
        if (cookie is not null)
        {
            request.Headers.Add("Cookie", $"{RefreshCookie.Name}={cookie}");
        }
        return await client.SendAsync(request);
    }

    private static string SetCookie(HttpResponseMessage response) => response.Headers.GetValues("Set-Cookie").Single();

    private static string CookieValue(HttpResponseMessage response) =>
        SetCookie(response).Split(';')[0][(RefreshCookie.Name.Length + 1)..];
}
