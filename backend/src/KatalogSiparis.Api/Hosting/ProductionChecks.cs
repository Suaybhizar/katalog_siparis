using KatalogSiparis.Api.Images;
using Microsoft.AspNetCore.HostFiltering;

namespace KatalogSiparis.Api.Hosting;

/// <summary>Geliştirme dışında güvensiz varsayılanlarla açılmayı engeller: eksik ayar sessizce değil, açılışta hata verir.</summary>
public static class ProductionChecks
{
    public const string AllowedHostsMessage = "AllowedHosts ayarı alan adlarını içermelidir (\"*\" olamaz).";
    public const string PublicBaseUrlMessage = "Images:PublicBaseUrl https ile başlayan tam adres olmalıdır.";

    public static IServiceCollection AddProductionChecks(
        this IServiceCollection services, IConfiguration configuration, IHostEnvironment environment)
    {
        if (environment.IsDevelopment())
        {
            return services;
        }

        services.AddOptions<HostFilteringOptions>()
            .Validate(_ => IsRestricted(configuration["AllowedHosts"]), AllowedHostsMessage)
            .ValidateOnStart();
        services.AddOptions<ImageOptions>()
            .Validate(o => Uri.TryCreate(o.PublicBaseUrl, UriKind.Absolute, out var uri) && uri.Scheme == Uri.UriSchemeHttps,
                PublicBaseUrlMessage)
            .ValidateOnStart();
        return services;
    }

    private static bool IsRestricted(string? hosts)
    {
        var names = (hosts ?? "").Split(';', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries);
        return names.Length > 0 && !names.Any(n => n is "*" or "[::]" or "0.0.0.0");
    }
}
