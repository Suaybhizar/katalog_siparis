using System.Text.Json;
using KatalogSiparis.Application.Common.Registration;

namespace KatalogSiparis.Application.DataImport;

/// <summary>Satırdaki tek hata. <paramref name="Column"/> boşsa hata satırın geneliyle ilgilidir.</summary>
public sealed record ImportError(string? Column, string Message);

/// <summary>
/// Aktarılmayan satır. <paramref name="Row"/> dosyadaki satır numarası, <paramref name="Values"/> şablon sütunlarının
/// sırasıyla özgün değerler (düzeltilebilir hata raporu bunlardan üretilir).
/// </summary>
public sealed record ImportRejectedRow(int Row, IReadOnlyList<string> Values, IReadOnlyList<ImportError> Errors);

/// <summary>ImportJob.ErrorReport içeriği. Hata yoksa da yazılır: sayılar ve hedef liste burada.</summary>
public sealed record ImportReport(
    int Added,
    int Updated,
    int Restored,
    int? PriceListId,
    string? PriceListName,
    IReadOnlyList<ImportRejectedRow> Rejected)
{
    public static readonly ImportReport Empty = new(0, 0, 0, null, null, []);

    public string ToJson() => RegistrationSupport.ToAuditJson(this);

    public static ImportReport FromJson(string? json) =>
        string.IsNullOrEmpty(json) ? Empty : JsonSerializer.Deserialize<ImportReport>(json) ?? Empty;
}
