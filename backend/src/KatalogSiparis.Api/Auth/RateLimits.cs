using System.Threading.RateLimiting;
using KatalogSiparis.Infrastructure.Identity;
using Microsoft.AspNetCore.RateLimiting;

namespace KatalogSiparis.Api.Auth;

/// <summary>
/// Yerleşik rate limiting. Giriş ucu IP başına sıkı (kaba kuvvet denemesine karşı; hesap kilidiyle birlikte),
/// token yenileme daha gevşek. Ayrıca bütün uçlarda kullanıcı (girişsizse IP) başına genel bir üst sınır vardır.
/// Limitler "RateLimiting" bölümünden ayarlanır. Proxy arkasında gerçek IP için "Proxy:KnownProxies" doldurulmalıdır.
/// </summary>
public static class RateLimits
{
    public const string Login = "login";
    public const string Refresh = "refresh";

    /// <summary>Excel üretimi pahalıdır; kullanıcı başına.</summary>
    public const string Export = "export";

    public static IServiceCollection AddAppRateLimits(this IServiceCollection services, IConfiguration configuration)
    {
        var login = configuration.GetSection("RateLimiting:Login").Get<WindowLimit>() ?? new WindowLimit(5, 60);
        var refresh = configuration.GetSection("RateLimiting:Refresh").Get<WindowLimit>() ?? new WindowLimit(30, 60);
        var global = configuration.GetSection("RateLimiting:Global").Get<WindowLimit>() ?? new WindowLimit(600, 60);
        var export = configuration.GetSection("RateLimiting:Export").Get<WindowLimit>() ?? new WindowLimit(20, 60);

        return services.AddRateLimiter(options =>
        {
            options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
            options.GlobalLimiter = PartitionedRateLimiter.Create<HttpContext, string>(ctx => ByUserOrIp(ctx, global));
            options.AddPolicy(Login, ctx => ByIp(ctx, login));
            options.AddPolicy(Refresh, ctx => ByIp(ctx, refresh));
            options.AddPolicy(Export, ctx => ByUserOrIp(ctx, export));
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

    private static RateLimitPartition<string> ByUserOrIp(HttpContext ctx, WindowLimit limit) =>
        ctx.User.FindFirst(AppClaims.UserId)?.Value is { } userId ? Window($"user:{userId}", limit) : ByIp(ctx, limit);

    private static RateLimitPartition<string> ByIp(HttpContext ctx, WindowLimit limit) =>
        Window(ctx.Connection.RemoteIpAddress?.ToString() ?? "unknown", limit);

    private static RateLimitPartition<string> Window(string key, WindowLimit limit) =>
        RateLimitPartition.GetFixedWindowLimiter(
            key,
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = limit.PermitLimit,
                Window = TimeSpan.FromSeconds(limit.WindowSeconds),
                QueueLimit = 0,
            });

    private sealed record WindowLimit(int PermitLimit, int WindowSeconds);
}
