using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Infrastructure.Excel;
using KatalogSiparis.Infrastructure.Identity;
using KatalogSiparis.Infrastructure.Images;
using KatalogSiparis.Infrastructure.Persistence;
using KatalogSiparis.Infrastructure.Persistence.Interceptors;
using KatalogSiparis.Infrastructure.Persistence.Seed;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;

namespace KatalogSiparis.Infrastructure;

public static class DependencyInjection
{
    public const string ConnectionStringName = "Default";

    public static IServiceCollection AddInfrastructure(this IServiceCollection services, IConfiguration configuration)
    {
        // Varsayılan değer yok: ayarı unutulan sunucu sessizce başka bir veritabanına bağlanmasın.
        var connectionString = configuration.GetConnectionString(ConnectionStringName);
        if (string.IsNullOrWhiteSpace(connectionString))
        {
            throw new InvalidOperationException($"ConnectionStrings:{ConnectionStringName} tanımlı değil.");
        }

        services.TryAddSingleton(TimeProvider.System);
        services.AddJwtAuthentication(configuration);
        services.AddSingleton<IPasswordHasher, PasswordHasherAdapter>();
        services.AddScoped<AuditableEntityInterceptor>();

        services.AddDbContext<AppDbContext>((sp, options) =>
        {
            options.UseSqlServer(connectionString, sql => sql.EnableRetryOnFailure(3));
            // EF bu hataları SQL Server mesajıyla (kişisel veri içerebilir) loglar; hata zaten yakalayıcıda loglanıyor.
            options.ConfigureWarnings(w => w.Ignore(CoreEventId.SaveChangesFailed, CoreEventId.QueryIterationFailed));
            options.AddInterceptors(sp.GetRequiredService<AuditableEntityInterceptor>());
        });
        services.AddScoped<IAppDbContext>(sp => sp.GetRequiredService<AppDbContext>());
        services.AddSingleton<IProductSearch, SqlServerProductSearch>();
        services.AddSingleton<ICustomerSearch, SqlServerCustomerSearch>();
        services.AddSingleton<IThumbnailGenerator, SkiaThumbnailGenerator>();
        services.AddSingleton<IExcelReader, ClosedXmlExcelReader>();
        services.AddSingleton<IExcelWriter, ClosedXmlExcelWriter>();

        services.Configure<SeedOptions>(configuration.GetSection(SeedOptions.SectionName));
        services.AddScoped<DevelopmentSeeder>();

        services.AddHealthChecks().AddDbContextCheck<AppDbContext>("database");

        return services;
    }
}
