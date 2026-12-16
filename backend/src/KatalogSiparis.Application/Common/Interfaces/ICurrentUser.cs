namespace KatalogSiparis.Application.Common.Interfaces;

/// <summary>İsteği yapan kullanıcı. Faz 2'de JWT'den okunacak.</summary>
public interface ICurrentUser
{
    int? UserId { get; }

    /// <summary>Denetim alanlarına (CreatedBy/UpdatedBy) yazılan ad.</summary>
    string Name { get; }
}
