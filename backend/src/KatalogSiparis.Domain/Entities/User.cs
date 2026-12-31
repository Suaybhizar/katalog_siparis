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

    /// <summary>
    /// Sipariş durumunu değiştirme iznini veren Admin (D-057). Boşsa izin yok; ayrı bir bayrak tutulmaz.
    /// </summary>
    public int? OrderStatusGrantedByUserId { get; private set; }
    public User? OrderStatusGrantedByUser { get; private set; }

    /// <summary>UTC. İzin varsa dolu.</summary>
    public DateTime? OrderStatusGrantedAt { get; private set; }

    public bool CanChangeOrderStatus => OrderStatusGrantedByUserId is not null;

    public byte[] RowVersion { get; set; } = [];

    public ICollection<RefreshToken> RefreshTokens { get; } = [];

    /// <summary>İzni verir. Zaten varsa ilk veren ve tarih korunur.</summary>
    public void GrantOrderStatus(int grantedByUserId, DateTime utcNow)
    {
        if (!Orders.OrderWorkflow.CanHoldPermission(Role))
        {
            throw new InvalidOperationException($"{Role} rolüne sipariş durumu izni verilemez.");
        }
        if (CanChangeOrderStatus)
        {
            return;
        }
        OrderStatusGrantedByUserId = grantedByUserId;
        OrderStatusGrantedAt = utcNow;
    }

    public void RevokeOrderStatus()
    {
        OrderStatusGrantedByUserId = null;
        OrderStatusGrantedByUser = null;
        OrderStatusGrantedAt = null;
    }
}
