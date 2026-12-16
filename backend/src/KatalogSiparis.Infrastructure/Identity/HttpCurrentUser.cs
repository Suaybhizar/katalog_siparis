using System.Globalization;
using KatalogSiparis.Application.Common.Interfaces;
using Microsoft.AspNetCore.Http;

namespace KatalogSiparis.Infrastructure.Identity;

/// <summary>
/// Kimliği doğrulanmış istekte kullanıcıyı JWT claim'lerinden okur.
/// İstek yoksa (açılışta seed, arka plan işi) veya istek anonimse "system" olur.
/// </summary>
public sealed class HttpCurrentUser(IHttpContextAccessor accessor) : ICurrentUser
{
    public const string SystemName = "system";

    public int? UserId
    {
        get
        {
            var principal = accessor.HttpContext?.User;
            if (principal?.Identity?.IsAuthenticated != true)
            {
                return null;
            }

            var value = principal.FindFirst(AppClaims.UserId)?.Value;
            return int.TryParse(value, NumberStyles.None, CultureInfo.InvariantCulture, out var id) ? id : null;
        }
    }

    public string? IpAddress => accessor.HttpContext?.Connection.RemoteIpAddress?.ToString();

    public string Name => UserId is { } id ? string.Create(CultureInfo.InvariantCulture, $"user:{id}") : SystemName;
}
