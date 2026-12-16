using System.Text.RegularExpressions;
using Serilog.Context;

namespace KatalogSiparis.Api.Middleware;

/// <summary>
/// Her isteğe bir kimlik verir: istemci X-Correlation-Id gönderdiyse o, yoksa yeni.
/// Kimlik yanıt başlığına ve tüm log satırlarına eklenir.
/// </summary>
public sealed partial class CorrelationIdMiddleware(RequestDelegate next)
{
    public const string HeaderName = "X-Correlation-Id";

    public async Task InvokeAsync(HttpContext context)
    {
        var incoming = context.Request.Headers[HeaderName].ToString();
        // Log enjeksiyonuna karşı yalnızca kısa ve güvenli karakterli değer kabul edilir.
        var correlationId = SafeValue().IsMatch(incoming) ? incoming : Guid.NewGuid().ToString("N");

        context.TraceIdentifier = correlationId;
        context.Response.OnStarting(() =>
        {
            context.Response.Headers[HeaderName] = correlationId;
            return Task.CompletedTask;
        });

        using (LogContext.PushProperty("CorrelationId", correlationId))
        {
            await next(context);
        }
    }

    [GeneratedRegex("^[A-Za-z0-9-]{1,64}$")]
    private static partial Regex SafeValue();
}
