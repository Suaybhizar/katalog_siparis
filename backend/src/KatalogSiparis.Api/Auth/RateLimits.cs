using System.Threading.RateLimiting;
using Microsoft.AspNetCore.RateLimiting;

namespace KatalogSiparis.Api.Auth;

/// <summary>
/// Yerleşik rate limiting. Giriş ucu IP başına sıkı (kaba kuvvet denemesine karşı; hesap kilidiyle birlikte),
/// token yenileme daha gevşek. Limitler "RateLimiting" bölümünden ayarlanır.
/// Not: sunucu bir ters vekil (proxy) arkasına konursa gerçek IP için ForwardedHeaders ayarlanmalı (Faz 10).
/// </summary>
public static class RateLimits
{
    public const string Login = "login";
    public const string Refresh = "refresh";

    public static IServiceCollection AddAppRateLimits(this IServiceCollection services, IConfiguration configuration)
    {
        var login = configuration.GetSection("RateLimiting:Login").Get<WindowLimit>() ?? new WindowLimit(5, 60);
        var refresh = configuration.GetSection("RateLimiting:Refresh").Get<WindowLimit>() ?? new WindowLimit(30, 60);

        return services.AddRateLimiter(options =>
        {
            options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
            options.AddPolicy(Login, ctx => ByIp(ctx, login));
            options.AddPolicy(Refresh, ctx => ByIp(ctx, refresh));
            options.OnRejected = (context, _) =>
            {
                if (context.Lease.TryGetMetadata(MetadataName.RetryAfter, out var retryAfter))
                {
                    context.HttpContext.Response.Headers.RetryAfter =
                        ((int)Math.Ceiling(retryAfter.TotalSeconds)).ToString(System.Globalization.CultureInfo.InvariantCulture);
                }
                return ValueTask.CompletedTask;
            };
        });
    }

    private static RateLimitPartition<string> ByIp(HttpContext ctx, WindowLimit limit) =>
        RateLimitPartition.GetFixedWindowLimiter(
            ctx.Connection.RemoteIpAddress?.ToString() ?? "unknown",
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = limit.PermitLimit,
                Window = TimeSpan.FromSeconds(limit.WindowSeconds),
                QueueLimit = 0,
            });

    private sealed record WindowLimit(int PermitLimit, int WindowSeconds);
}
