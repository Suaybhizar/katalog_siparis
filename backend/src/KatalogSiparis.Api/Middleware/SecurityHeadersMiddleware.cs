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
