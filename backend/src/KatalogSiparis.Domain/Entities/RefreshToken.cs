using KatalogSiparis.Domain.Common;

namespace KatalogSiparis.Domain.Entities;

/// <summary>Token'ın kendisi değil, hash'i saklanır.</summary>
public class RefreshToken : BaseEntity
{
    public int UserId { get; set; }
    public User? User { get; set; }

    /// <summary>
    /// Girişte üretilir, yenilemede aynı kalır; access token'daki "sid". Oturumun iptal edilmemiş bir kaydı yoksa
    /// access token da geçersizdir (D-060).
    /// </summary>
    public Guid SessionId { get; set; }

    /// <summary>UTC. Giriş anı; yenileme oturumu bu tarihten sonra sınırsız uzatamaz.</summary>
    public DateTime SessionStartedAt { get; set; }

    public required string TokenHash { get; set; }

    /// <summary>UTC.</summary>
    public DateTime ExpiresAt { get; set; }

    /// <summary>UTC.</summary>
    public DateTime? RevokedAt { get; set; }

    public string? ReplacedByTokenHash { get; set; }
}
