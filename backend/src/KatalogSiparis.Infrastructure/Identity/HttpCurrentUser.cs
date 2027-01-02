using System.Globalization;
using System.Security.Claims;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Enums;
using Microsoft.AspNetCore.Http;

namespace KatalogSiparis.Infrastructure.Identity;

/// <summary>
/// Kimliği doğrulanmış istekte kullanıcıyı JWT claim'lerinden okur.
/// İstek yoksa (açılışta seed, arka plan işi) veya istek anonimse "system" olur.
/// </summary>
public sealed class HttpCurrentUser(IHttpContextAccessor accessor) : ICurrentUser
{
    public const string SystemName = "system";

    public int? UserId => ReadInt(Authenticated(), AppClaims.UserId);

    /// <summary>Token rolü adla yazar ("Dealer"); sayısal değer ("4") kabul edilmez.</summary>
    public UserRole? Role => ReadRole(Authenticated());

    public int? CustomerId => ReadInt(Authenticated(), AppClaims.CustomerId);

    public Guid? SessionId => ReadSessionId(Authenticated());

    public string? IpAddress => accessor.HttpContext?.Connection.RemoteIpAddress?.ToString();

    public string Name => UserId is { } id ? string.Create(CultureInfo.InvariantCulture, $"user:{id}") : SystemName;

    private ClaimsPrincipal? Authenticated()
    {
        var principal = accessor.HttpContext?.User;
        return principal?.Identity?.IsAuthenticated == true ? principal : null;
    }

    internal static Guid? ReadSessionId(ClaimsPrincipal? principal) =>
        Guid.TryParseExact(principal?.FindFirst(AppClaims.SessionId)?.Value, "N", out var id) ? id : null;

    internal static UserRole? ReadRole(ClaimsPrincipal? principal)
    {
        var value = principal?.FindFirst(AppClaims.Role)?.Value;
        foreach (var role in Enum.GetValues<UserRole>())
        {
            if (string.Equals(value, role.ToString(), StringComparison.Ordinal))
            {
                return role;
            }
        }

        return null;
    }

    internal static int? ReadInt(ClaimsPrincipal? principal, string claim)
    {
        var value = principal?.FindFirst(claim)?.Value;
        return int.TryParse(value, NumberStyles.None, CultureInfo.InvariantCulture, out var id) ? id : null;
    }
}
