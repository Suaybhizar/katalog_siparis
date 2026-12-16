namespace KatalogSiparis.Application.Common.Interfaces;

/// <summary>İsteği yapan kullanıcı (JWT'den). İstek dışında (açılış, arka plan işi) "system".</summary>
public interface ICurrentUser
{
    int? UserId { get; }

    /// <summary>Denetim alanlarına (CreatedBy/UpdatedBy) yazılan ad: "user:12" veya "system". E-posta yazılmaz.</summary>
    string Name { get; }
}
