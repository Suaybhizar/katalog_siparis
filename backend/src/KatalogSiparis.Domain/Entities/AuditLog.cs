using KatalogSiparis.Domain.Common;

namespace KatalogSiparis.Domain.Entities;

/// <summary>Kim, neyi, ne zaman değiştirdi veya görüntüledi (KVKK).</summary>
public class AuditLog : BaseEntity
{
    public int? UserId { get; set; }
    public required string Action { get; set; }
    public required string Entity { get; set; }
    public string? EntityId { get; set; }

    /// <summary>JSON.</summary>
    public string? OldValues { get; set; }

    /// <summary>JSON.</summary>
    public string? NewValues { get; set; }

    public string? Ip { get; set; }
}
