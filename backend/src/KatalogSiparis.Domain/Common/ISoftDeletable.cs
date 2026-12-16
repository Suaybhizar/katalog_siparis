namespace KatalogSiparis.Domain.Common;

/// <summary>Silinen kayıt veritabanında kalır, sorgularda görünmez.</summary>
public interface ISoftDeletable
{
    bool IsDeleted { get; set; }

    /// <summary>UTC.</summary>
    DateTime? DeletedAt { get; set; }
}
