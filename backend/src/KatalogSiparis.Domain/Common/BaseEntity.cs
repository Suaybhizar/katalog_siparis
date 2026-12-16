namespace KatalogSiparis.Domain.Common;

/// <summary>Tüm tabloların ortak alanları. Denetim alanlarını DbContext doldurur.</summary>
public abstract class BaseEntity
{
    public int Id { get; set; }

    /// <summary>UTC.</summary>
    public DateTime CreatedAt { get; set; }

    /// <summary>UTC.</summary>
    public DateTime? UpdatedAt { get; set; }

    public string? CreatedBy { get; set; }
    public string? UpdatedBy { get; set; }
}
