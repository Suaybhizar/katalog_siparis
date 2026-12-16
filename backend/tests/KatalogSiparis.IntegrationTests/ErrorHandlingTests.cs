using System.Net;
using System.Net.Http.Json;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.IntegrationTests;

[Collection(ApiTestGroup.Name)]
public class ErrorHandlingTests(ApiFactory factory)
{
    [Fact]
    public async Task Unknown_route_returns_problem_details_404()
    {
        using var client = factory.CreateClient();

        var response = await client.GetAsync("/api/v1/olmayan-kaynak");

        response.StatusCode.Should().Be(HttpStatusCode.NotFound);
        response.Content.Headers.ContentType!.MediaType.Should().Be("application/problem+json");
    }

    [Fact]
    public async Task Unhandled_exception_returns_problem_details_without_internal_details()
    {
        using var client = factory.CreateClient();

        var response = await client.GetAsync(ApiFactory.ThrowPath);
        var body = await response.Content.ReadAsStringAsync();

        response.StatusCode.Should().Be(HttpStatusCode.InternalServerError);
        response.Content.Headers.ContentType!.MediaType.Should().Be("application/problem+json");
        body.Should().NotContain(ApiFactory.SecretErrorMessage);
        body.Should().NotContain("InvalidOperationException");
        body.Should().NotContain(" at ");

        var problem = await response.Content.ReadFromJsonAsync<ProblemDetails>();
        problem!.Title.Should().Be("Beklenmeyen bir hata oluştu.");
        problem.Extensions.Should().ContainKey("traceId");
    }
}
