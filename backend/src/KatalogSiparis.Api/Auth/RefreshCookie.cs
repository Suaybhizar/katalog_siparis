using KatalogSiparis.Application.Auth;
using KatalogSiparis.Application.Common.Exceptions;
using Microsoft.AspNetCore.Cors.Infrastructure;
using Microsoft.Extensions.Options;

namespace KatalogSiparis.Api.Auth;

/// <summary>"Auth:RefreshCookie" bölümü.</summary>
public sealed class RefreshCookieOptions
{
    public const string SectionName = "Auth:RefreshCookie";

    /// <summary>
    /// Web ile API aynı sitede olmalıdır (ör. app.ornek.com ve api.ornek.com). Geliştirmede web http, API https
    /// localhost'ta olduğu için tarayıcı ayrı site sayar; yalnızca orada None.
    /// </summary>
    public SameSiteMode SameSite { get; set; } = SameSiteMode.Strict;
}

/// <summary>Çerez kipinde giriş/yenileme yanıtı: refresh token gövdede yoktur.</summary>
public sealed record CookieSession(
    string AccessToken, DateTime AccessTokenExpiresAt, DateTime RefreshTokenExpiresAt, UserSummary User);

/// <summary>
/// Web oturumu (D-054): refresh token'ı sayfadaki script okuyamasın diye HttpOnly çerezde tutar.
/// <para>
/// CSRF: çerez yalnızca <see cref="ModeHeader"/> başlığı varsa okunur (başka site bu başlığı CORS izni olmadan
/// gönderemez) ve Origin izinli olmalıdır. Diğer uçlar Bearer ister, çereze bakmaz.
/// </para>
/// </summary>
public sealed class RefreshCookie(IOptions<RefreshCookieOptions> options, IOptions<CorsOptions> cors)
{
    public const string ModeHeader = "X-Session-Mode";
    public const string CookieMode = "cookie";
    public const string Name = "__Secure-katalog-refresh";
    public const string Path = "/api/v1/auth";
    public const string OriginMessage = "Bu adresten oturum açılamaz.";

    /// <summary>İstek çerez kipinde mi? Çerez kipinde izinsiz Origin 403 alır.</summary>
    public bool IsRequested(HttpRequest request)
    {
        if (request.Headers[ModeHeader] != CookieMode)
        {
            return false;
        }

        // Tarayıcı POST isteğinde Origin'i kendisi yazar; yoksa istek tarayıcıdan gelmiyordur.
        var origin = request.Headers.Origin.ToString();
        var self = $"{request.Scheme}://{request.Host.ToUriComponent()}";
        if (!string.Equals(origin, self, StringComparison.OrdinalIgnoreCase)
            && (origin.Length == 0 || cors.Value.GetPolicy(CorsPolicies.Client)?.IsOriginAllowed(origin) != true))
        {
            throw new ForbiddenException(OriginMessage);
        }
        return true;
    }

    public static string? Read(HttpRequest request) => request.Cookies[Name];

    public CookieSession Write(HttpResponse response, AuthResult result)
    {
        var cookie = Options();
        cookie.Expires = new DateTimeOffset(DateTime.SpecifyKind(result.RefreshTokenExpiresAt, DateTimeKind.Utc));
        response.Cookies.Append(Name, result.RefreshToken, cookie);
        return new CookieSession(result.AccessToken, result.AccessTokenExpiresAt, result.RefreshTokenExpiresAt, result.User);
    }

    public void Delete(HttpResponse response) => response.Cookies.Delete(Name, Options());

    private CookieOptions Options() => new()
    {
        HttpOnly = true,
        Secure = true,
        SameSite = options.Value.SameSite,
        Path = Path,
        IsEssential = true,
    };
}

public static class CorsPolicies
{
    public const string Client = "Client";
}
