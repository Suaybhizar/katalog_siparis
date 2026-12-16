using Microsoft.AspNetCore.Hosting;
using Microsoft.Extensions.Options;

namespace KatalogSiparis.IntegrationTests;

[Collection(ApiTestGroup.Name)]
public sealed class StartupTests(ApiFactory factory)
{
    [Theory]
    [InlineData("")]
    [InlineData("kisa-anahtar")]
    public async Task Api_does_not_start_without_a_strong_jwt_key(string key)
    {
        await using var host = factory.WithWebHostBuilder(b =>
        {
            b.UseSetting("Jwt:Key", key);
            b.UseSetting("Database:MigrateAndSeedOnStartup", "false");
        });

        var start = () => host.CreateClient();

        start.Should().Throw<OptionsValidationException>().WithMessage("*Jwt:Key*");
    }
}
