using KatalogSiparis.Application.Auth;
using KatalogSiparis.Application.Common.Interfaces;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Options;
using Microsoft.IdentityModel.Tokens;

namespace KatalogSiparis.Infrastructure.Identity;

internal static class AuthenticationSetup
{
    /// <summary>Token doğrulamada sunucular arası saat farkı toleransı.</summary>
    public static readonly TimeSpan ClockSkew = TimeSpan.FromSeconds(30);

    public static IServiceCollection AddJwtAuthentication(this IServiceCollection services, IConfiguration configuration)
    {
        // Anahtar yoksa veya kısaysa uygulama açılmaz; imzasız/zayıf token ile çalışmak yerine erken hata.
        services.AddOptions<JwtOptions>()
            .Bind(configuration.GetSection(JwtOptions.SectionName))
            .Validate(o => o.IsValid,
                $"Jwt ayarları geçersiz: Jwt:Key en az {JwtOptions.MinKeyBytes} bayt olmalı (user-secrets), süreler pozitif olmalı.")
            .ValidateOnStart();

        services.AddHttpContextAccessor();
        services.TryAddScoped<ICurrentUser, HttpCurrentUser>();
        services.AddSingleton<ITokenService, JwtTokenService>();

        services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme).AddJwtBearer();
        services.AddOptions<JwtBearerOptions>(JwtBearerDefaults.AuthenticationScheme)
            .Configure<IOptions<JwtOptions>, TimeProvider>((bearer, jwt, time) =>
            {
                var o = jwt.Value;
                bearer.MapInboundClaims = false;
                bearer.TimeProvider = time;
                bearer.Events = new JwtBearerEvents { OnTokenValidated = EnsureSessionIsOpenAsync };
                bearer.TokenValidationParameters = new TokenValidationParameters
                {
                    ValidateIssuer = true,
                    ValidIssuer = o.Issuer,
                    ValidateAudience = true,
                    ValidAudience = o.Audience,
                    ValidateIssuerSigningKey = true,
                    IssuerSigningKey = new SymmetricSecurityKey(o.KeyBytes),
                    ValidAlgorithms = [SecurityAlgorithms.HmacSha256],
                    RequireExpirationTime = true,
                    ValidateLifetime = true,
                    ClockSkew = ClockSkew,
                    // Süre kontrolü TimeProvider ile: testlerde saat ileri sarılabilir.
                    LifetimeValidator = (notBefore, expires, _, _) =>
                    {
                        var now = time.GetUtcNow().UtcDateTime;
                        return expires is { } exp && exp.ToUniversalTime() > now - ClockSkew
                            && (notBefore is not { } nbf || nbf.ToUniversalTime() <= now + ClockSkew);
                    },
                    NameClaimType = AppClaims.Name,
                    RoleClaimType = AppClaims.Role,
                };
            });

        return services;
    }

    /// <summary>
    /// İmza ve süre yetmez: çıkış, pasifleştirme, şifre sıfırlama ve rol değişikliği elde kalan access token'ı da hemen
    /// geçersiz kılar (ASVS 7.4.1, 7.4.2; D-060).
    /// </summary>
    private static async Task EnsureSessionIsOpenAsync(TokenValidatedContext context)
    {
        var principal = context.Principal;
        if (HttpCurrentUser.ReadInt(principal, AppClaims.UserId) is { } userId
            && HttpCurrentUser.ReadRole(principal) is { } role
            && HttpCurrentUser.ReadSessionId(principal) is { } sessionId
            && await context.HttpContext.RequestServices.GetRequiredService<SessionGuard>().IsOpenAsync(
                sessionId, userId, role, HttpCurrentUser.ReadInt(principal, AppClaims.CustomerId), context.HttpContext.RequestAborted))
        {
            return;
        }
        context.Fail("Oturum kapalı.");
    }
}
