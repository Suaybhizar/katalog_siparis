using System.Net;

namespace KatalogSiparis.IntegrationTests;

[Collection(ApiTestGroup.Name)]
public class HealthTests(ApiFactory factory)
{
    [Fact]
    public async Task Health_returns_healthy_with_database_check()
    {
        using var client = factory.CreateClient();

        var response = await client.GetAsync("/health");

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        (await response.Content.ReadAsStringAsync()).Should().Be("Healthy");
    }

    [Fact]
    public async Task Responses_carry_correlation_id_and_security_headers()
    {
        using var client = factory.CreateClient();

        var response = await client.GetAsync("/health");

        response.Headers.GetValues("X-Correlation-Id").Single().Should().NotBeNullOrWhiteSpace();
        response.Headers.GetValues("X-Content-Type-Options").Should().Equal("nosniff");
        response.Headers.GetValues("X-Frame-Options").Should().Equal("DENY");
        response.Headers.GetValues("Permissions-Policy").Single().Should().Contain("camera=()");
        response.Headers.GetValues("Cross-Origin-Opener-Policy").Should().Equal("same-origin");
        response.Headers.GetValues("Cross-Origin-Resource-Policy").Should().Equal("same-site");
    }

    [Fact]
    public async Task Valid_incoming_correlation_id_is_echoed_and_unsafe_one_is_replaced()
    {
        using var client = factory.CreateClient();

        using var ok = new HttpRequestMessage(HttpMethod.Get, "/health");
        ok.Headers.Add("X-Correlation-Id", "abc-123");
        (await client.SendAsync(ok)).Headers.GetValues("X-Correlation-Id").Single().Should().Be("abc-123");

        using var bad = new HttpRequestMessage(HttpMethod.Get, "/health");
        bad.Headers.TryAddWithoutValidation("X-Correlation-Id", "kötü değer\r\nsahte-log");
        (await client.SendAsync(bad)).Headers.GetValues("X-Correlation-Id").Single().Should().NotContain("sahte");
    }
}
