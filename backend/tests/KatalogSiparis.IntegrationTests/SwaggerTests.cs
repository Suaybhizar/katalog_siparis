using System.Net;
using Microsoft.AspNetCore.Hosting;

namespace KatalogSiparis.IntegrationTests;

[Collection(ApiTestGroup.Name)]
public class SwaggerTests(ApiFactory factory)
{
    [Fact]
    public async Task Swagger_is_available_in_development()
    {
        using var client = factory.CreateClient();

        var response = await client.GetAsync("/swagger/v1/swagger.json");

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        var json = await response.Content.ReadAsStringAsync();
        json.Should().Contain("\"bearer\"", "Swagger'da Authorize düğmesi için Bearer şeması tanımlı olmalı");
    }

    [Fact]
    public async Task Swagger_is_not_exposed_in_production()
    {
        await using var production = factory.WithWebHostBuilder(b =>
        {
            b.UseEnvironment("Production");
            b.UseSetting("Database:MigrateAndSeedOnStartup", "false");
        });
        using var client = production.CreateClient();

        var response = await client.GetAsync("/swagger/v1/swagger.json");

        response.StatusCode.Should().Be(HttpStatusCode.NotFound);
    }
}
