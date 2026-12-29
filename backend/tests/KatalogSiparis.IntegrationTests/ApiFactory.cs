using KatalogSiparis.Application.Customers;
using KatalogSiparis.Application.Products;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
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

    /// <summary>?email=...: kayıtlı e-postayı doğrudan yeniden ekler (servis kontrolü yok); indeks ihlali doğar.</summary>
    public const string DuplicateUserPath = "/__test/duplicate-user";
    public const string ProductsPath = "/__test/products";
    public const string CustomersPath = "/__test/customers";

    /// <summary>/__test/policy/{ad}: verilen rol politikasını isteğin kullanıcısıyla değerlendirir (200/401/403).</summary>
    public const string PolicyPath = "/__test/policy";

    public static readonly string ConnectionString =
        Environment.GetEnvironmentVariable("KATALOG_TEST_CONNECTION")
        ?? @"Server=(localdb)\MSSQLLocalDB;Database=KatalogSiparis_Test;Trusted_Connection=True;TrustServerCertificate=True";

    // Test başına rastgele; repoda şifre yok.
    public string AdminPassword { get; } = "Adm!" + Guid.NewGuid().ToString("N");
    public string UserPassword { get; } = "Usr!" + Guid.NewGuid().ToString("N");
    public string JwtKey { get; } = Convert.ToBase64String(System.Security.Cryptography.RandomNumberGenerator.GetBytes(48));

    /// <summary>Ürün görselleri için geçici klasör; test sonunda silinir.</summary>
    public string ImagesRoot { get; } = Path.Combine(Path.GetTempPath(), "katalog-test-images-" + Guid.NewGuid().ToString("N"));

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Development");
        builder.UseSetting("ConnectionStrings:Default", ConnectionString);
        builder.UseSetting("Database:MigrateAndSeedOnStartup", "true");
        builder.UseSetting("Seed:AdminPassword", AdminPassword);
        builder.UseSetting("Seed:DefaultUserPassword", UserPassword);
        builder.UseSetting("Jwt:Key", JwtKey);
        builder.UseSetting("Images:RootPath", ImagesRoot);
        // Paylaşılan sunucuda testler birbirinin giriş limitine takılmasın; limit testi ayrı sunucuda.
        builder.UseSetting("RateLimiting:Login:PermitLimit", "10000");
        builder.UseSetting("RateLimiting:Refresh:PermitLimit", "10000");
        builder.UseSetting("RateLimiting:Export:PermitLimit", "10000");
        builder.UseSetting("RateLimiting:Global:PermitLimit", "1000000");
        builder.ConfigureServices(services => services.AddTransient<IStartupFilter, ThrowingEndpointFilter>());
    }

    /// <summary>Üretim ortamı, açılış denetimlerinin istediği ayarlarla.</summary>
    public static void UseProduction(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Production");
        builder.UseSetting("AllowedHosts", "localhost");
        builder.UseSetting("Images:PublicBaseUrl", "https://api.ornek.test");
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

    async Task IAsyncLifetime.DisposeAsync()
    {
        await base.DisposeAsync();
        if (Directory.Exists(ImagesRoot))
        {
            Directory.Delete(ImagesRoot, recursive: true);
        }
    }

    /// <summary>
    /// Ana hattın sonuna yalnızca testte var olan uçlar ekler: hata fırlatan uç ve kayıt servislerini
    /// gerçek API hattından (hata yakalayıcı, ProblemDetails) geçiren iki uç. Gerçek ürün/müşteri
    /// endpoint'leri kimlik doğrulamayla birlikte gelecek (Faz 2 sonrası).
    /// </summary>
    private sealed class ThrowingEndpointFilter : IStartupFilter
    {
        public Action<IApplicationBuilder> Configure(Action<IApplicationBuilder> next) => app =>
        {
            next(app);
            app.Map(ThrowPath, b => b.Run(_ => throw new InvalidOperationException(SecretErrorMessage)));
            app.Map(DuplicateUserPath, b => b.Run(async ctx =>
            {
                var db = ctx.RequestServices.GetRequiredService<AppDbContext>();
                db.Users.Add(new Domain.Entities.User { Email = ctx.Request.Query["email"]!, PasswordHash = "x", FullName = "x" });
                await db.SaveChangesAsync();
            }));
            app.Map(ProductsPath, b => b.Run(async ctx =>
            {
                var input = await ctx.Request.ReadFromJsonAsync<ProductInput>();
                var result = await ctx.RequestServices.GetRequiredService<ProductRegistrationService>().AddAsync(input!);
                await WriteResultAsync(ctx, result.Entity.Id, result.Restored);
            }));
            app.Map(PolicyPath, b => b.Run(async ctx =>
            {
                if (ctx.User.Identity?.IsAuthenticated != true)
                {
                    ctx.Response.StatusCode = StatusCodes.Status401Unauthorized;
                    return;
                }
                var policy = ctx.Request.Path.Value!.TrimStart('/');
                var result = await ctx.RequestServices.GetRequiredService<IAuthorizationService>().AuthorizeAsync(ctx.User, policy);
                ctx.Response.StatusCode = result.Succeeded ? StatusCodes.Status200OK : StatusCodes.Status403Forbidden;
            }));
            app.Map(CustomersPath, b => b.Run(async ctx =>
            {
                var input = await ctx.Request.ReadFromJsonAsync<CustomerInput>();
                var result = await ctx.RequestServices.GetRequiredService<CustomerRegistrationService>().AddAsync(input!);
                await WriteResultAsync(ctx, result.Entity.Id, result.Restored);
            }));
        };

        private static Task WriteResultAsync(HttpContext ctx, int id, bool restored)
        {
            ctx.Response.StatusCode = restored ? StatusCodes.Status200OK : StatusCodes.Status201Created;
            return ctx.Response.WriteAsJsonAsync(new RegistrationResponse(id, restored));
        }
    }
}

public sealed record RegistrationResponse(int Id, bool Restored);

[CollectionDefinition(Name)]
public sealed class ApiTestGroup : ICollectionFixture<ApiFactory>
{
    public const string Name = "api";
}
