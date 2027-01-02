using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.Application.Common.Interfaces;

/// <summary>İsteği yapan kullanıcı (JWT'den). İstek dışında (açılış, arka plan işi) "system".</summary>
public interface ICurrentUser
{
    int? UserId { get; }

    /// <summary>Token'daki rol. İstek dışında veya anonimse null.</summary>
    UserRole? Role { get; }

    /// <summary>Bayinin bağlı olduğu müşteri (yalnızca bayide dolu). Nesne bazlı yetki bu değere dayanır.</summary>
    int? CustomerId { get; }

    /// <summary>Access token'ın oturumu. İstek dışında veya anonimse null.</summary>
    Guid? SessionId => null;

    /// <summary>Denetim alanlarına (CreatedBy/UpdatedBy) yazılan ad: "user:12" veya "system". E-posta yazılmaz.</summary>
    string Name { get; }

    /// <summary>İstemci IP'si (denetim kaydı için). İstek dışında null.</summary>
    string? IpAddress { get; }
}
