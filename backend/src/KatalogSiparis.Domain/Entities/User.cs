using KatalogSiparis.Domain.Common;
using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.Domain.Entities;

public class User : BaseEntity, IHasRowVersion
{
    public required string Email { get; set; }
    public required string PasswordHash { get; set; }
    public required string FullName { get; set; }
    public UserRole Role { get; set; }
    public bool IsActive { get; set; } = true;

    /// <summary>Yalnızca bayi kullanıcılarında dolu.</summary>
    public int? CustomerId { get; set; }
    public Customer? Customer { get; set; }

    public int FailedLoginCount { get; set; }

    /// <summary>UTC. Doluysa ve gelecekteyse giriş engellenir.</summary>
    public DateTime? LockoutEnd { get; set; }

    public byte[] RowVersion { get; set; } = [];

    public ICollection<RefreshToken> RefreshTokens { get; } = [];
}
