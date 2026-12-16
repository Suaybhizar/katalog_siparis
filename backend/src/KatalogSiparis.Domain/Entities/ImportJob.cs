using KatalogSiparis.Domain.Common;
using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.Domain.Entities;

/// <summary>Excel ile toplu aktarım kaydı (Faz 6).</summary>
public class ImportJob : BaseEntity
{
    public required string FileName { get; set; }
    public ImportJobType Type { get; set; }
    public ImportJobStatus Status { get; set; } = ImportJobStatus.Pending;
    public int TotalRows { get; set; }
    public int SuccessRows { get; set; }

    /// <summary>Hatalı satırların raporu (JSON).</summary>
    public string? ErrorReport { get; set; }
}
