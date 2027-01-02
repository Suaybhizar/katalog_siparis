namespace KatalogSiparis.Api.Middleware;

/// <summary>Tarayıcıya yönelik temel güvenlik başlıkları (OWASP). Web sayfaları kendi CSP'sini WebAppSetup'ta alır.</summary>
public sealed class SecurityHeadersMiddleware(RequestDelegate next)
{
    public Task InvokeAsync(HttpContext context)
    {
        var headers = context.Response.Headers;
        headers.XContentTypeOptions = "nosniff";
        headers.XFrameOptions = "DENY";
        headers["Referrer-Policy"] = "no-referrer";
        // Web'de kamera kullanılmaz (barkod elle girilir, D-049); hiçbir sayfa bu yetkileri isteyemez.
        headers["Permissions-Policy"] = "camera=(), microphone=(), geolocation=(), payment=(), usb=()";
        headers["Cross-Origin-Opener-Policy"] = "same-origin";
        // same-site: geliştirmede web başka localhost portundan görselleri okur.
        headers["Cross-Origin-Resource-Policy"] = "same-site";

        // API yalnızca JSON döner; Swagger arayüzü script gerektirdiği için hariç.
        if (!context.Request.Path.StartsWithSegments("/swagger"))
        {
            headers.ContentSecurityPolicy = "default-src 'none'; frame-ancestors 'none'";
        }

        // Yanıtlar token, fiyat ve müşteri bilgisi taşır; tarayıcı veya ara sunucu saklamasın.
        if (context.Request.Path.StartsWithSegments("/api"))
        {
            headers.CacheControl = "no-store";
        }

        return next(context);
    }
}
