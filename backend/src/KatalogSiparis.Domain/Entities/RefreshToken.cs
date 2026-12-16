using KatalogSiparis.Domain.Common;

namespace KatalogSiparis.Domain.Entities;

/// <summary>Token'ın kendisi değil, hash'i saklanır.</summary>
public class RefreshToken : BaseEntity
{
    public int UserId { get; set; }
    public User? User { get; set; }

    public required string TokenHash { get; set; }

    /// <summary>UTC.</summary>
    public DateTime ExpiresAt { get; set; }

    /// <summary>UTC.</summary>
    public DateTime? RevokedAt { get; set; }

    public string? ReplacedByTokenHash { get; set; }
}
