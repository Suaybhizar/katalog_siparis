namespace KatalogSiparis.Application.DataImport;

/// <summary>Aktarım geçmişi satırı. <paramref name="CreatedAt"/> UTC.</summary>
public sealed record ImportJobListItemDto(
    int Id,
    string FileName,
    string Type,
    string Status,
    int TotalRows,
    int SuccessRows,
    int RejectedRows,
    DateTime CreatedAt);

/// <summary>Aktarım ayrıntısı. <paramref name="Rejected"/> yalnızca ilk satırlardır; tamamı hata raporu dosyasında.</summary>
public sealed record ImportJobDto(
    int Id,
    string FileName,
    string Type,
    string Status,
    int TotalRows,
    int SuccessRows,
    int RejectedRows,
    DateTime CreatedAt,
    int Added,
    int Updated,
    int Restored,
    int? PriceListId,
    string? PriceListName,
    IReadOnlyList<ImportRejectedRow> Rejected);
