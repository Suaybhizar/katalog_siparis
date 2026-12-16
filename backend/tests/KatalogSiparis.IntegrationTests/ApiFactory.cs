using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>
/// Ayrı test veritabanına bağlı API. Her test çalıştırmasının başında veritabanı silinir;
/// uygulama açılırken migration'ları uygular ve seed verisini yükler.
/// Bağlantı dizesi KATALOG_TEST_CONNECTION ortam değişkeniyle değiştirilebilir (CI).
/// </summary>
public sealed class ApiFactory : WebApplicationFactory<Program>, IAsyncLifetime
{
    public const string ThrowPath = "/__test/throw";
    public const string SecretErrorMessage = "Test hatası: gizli ayrıntı";

    public static readonly string ConnectionString =
        Environment.GetEnvironmentVariable("KATALOG_TEST_CONNECTION")
        ?? @"Server=(localdb)\MSSQLLocalDB;Database=KatalogSiparis_Test;Trusted_Connection=True;TrustServerCertificate=True";

    // Test başına rastgele; repoda şifre yok.
    public string AdminPassword { get; } = "Adm!" + Guid.NewGuid().ToString("N");

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Development");
        builder.UseSetting("ConnectionStrings:Default", ConnectionString);
        builder.UseSetting("Database:MigrateAndSeedOnStartup", "true");
        builder.UseSetting("Seed:AdminPassword", AdminPassword);
        builder.UseSetting("Seed:DefaultUserPassword", "Usr!" + Guid.NewGuid().ToString("N"));
        builder.ConfigureServices(services => services.AddTransient<IStartupFilter, ThrowingEndpointFilter>());
    }

    public async Task InitializeAsync()
    {
        var options = new DbContextOptionsBuilder<AppDbContext>().UseSqlServer(ConnectionString).Options;
        await using (var db = new AppDbContext(options))
        {
            await db.Database.EnsureDeletedAsync();
        }

        // Sunucuyu başlat: migration + seed burada çalışır.
        _ = Server;
    }

    async Task IAsyncLifetime.DisposeAsync() => await base.DisposeAsync();

    /// <summary>Hata yönetimini sınamak için ana hattın sonuna hata fırlatan bir uç ekler.</summary>
    private sealed class ThrowingEndpointFilter : IStartupFilter
    {
        public Action<IApplicationBuilder> Configure(Action<IApplicationBuilder> next) => app =>
        {
            next(app);
            app.Map(ThrowPath, b => b.Run(_ => throw new InvalidOperationException(SecretErrorMessage)));
        };
    }
}

[CollectionDefinition(Name)]
public sealed class ApiTestGroup : ICollectionFixture<ApiFactory>
{
    public const string Name = "api";
}
