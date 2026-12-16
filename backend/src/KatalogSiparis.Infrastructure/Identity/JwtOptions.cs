using System.Text;

namespace KatalogSiparis.Infrastructure.Identity;

/// <summary>"Jwt" bölümü. <see cref="Key"/> gizlidir: yalnızca user-secrets veya ortam değişkeninde.</summary>
public sealed class JwtOptions
{
    public const string SectionName = "Jwt";

    /// <summary>HMAC-SHA256 için en az 32 bayt.</summary>
    public const int MinKeyBytes = 32;

    public string Issuer { get; set; } = "KatalogSiparis";
    public string Audience { get; set; } = "KatalogSiparis";
    public string Key { get; set; } = "";
    public int AccessTokenMinutes { get; set; } = 15;
    public int RefreshTokenDays { get; set; } = 14;

    internal byte[] KeyBytes => Encoding.UTF8.GetBytes(Key);

    internal bool IsValid =>
        Encoding.UTF8.GetByteCount(Key) >= MinKeyBytes
        && AccessTokenMinutes is > 0 and <= 60
        && RefreshTokenDays is > 0 and <= 90
        && !string.IsNullOrWhiteSpace(Issuer)
        && !string.IsNullOrWhiteSpace(Audience);
}
