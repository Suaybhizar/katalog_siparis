using System.Net;
using Microsoft.AspNetCore.HttpOverrides;

namespace KatalogSiparis.Api.Hosting;

/// <summary>
/// Ters vekil (proxy) arkasında gerçek istemci IP'si ve https bilgisi. Başlık yalnızca "Proxy:KnownProxies"
/// listesindeki adresten gelirse kabul edilir; liste boşsa özellik kapalıdır. Aksi halde herkes
/// X-Forwarded-For yazıp giriş sınırını ve denetim kaydındaki IP'yi aldatabilirdi.
/// </summary>
public static class ProxySetup
{
    public const string SectionName = "Proxy:KnownProxies";

    public static IApplicationBuilder UseKnownProxies(this IApplicationBuilder app, IConfiguration configuration)
    {
        var addresses = configuration.GetSection(SectionName).Get<string[]>() ?? [];
        if (addresses.Length == 0)
        {
            return app;
        }

        var options = new ForwardedHeadersOptions
        {
            // X-Forwarded-Host bilerek alınmaz; görsel adresi Images:PublicBaseUrl'den gelir.
            ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto,
            ForwardLimit = 1,
        };
        // Varsayılan listede loopback vardır; yalnızca ayardaki adresler kalsın.
        options.KnownIPNetworks.Clear();
        options.KnownProxies.Clear();
        foreach (var address in addresses)
        {
            options.KnownProxies.Add(IPAddress.TryParse(address, out var ip)
                ? ip
                : throw new InvalidOperationException($"{SectionName} geçersiz IP adresi içeriyor: {address}"));
        }
        return app.UseForwardedHeaders(options);
    }
}
