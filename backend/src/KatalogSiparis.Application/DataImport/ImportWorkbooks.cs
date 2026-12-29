using System.Globalization;
using KatalogSiparis.Application.Catalog;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.Application.DataImport;

/// <summary>Şablon, hata raporu ve geri yüklenebilir veri sayfalarının içeriği.</summary>
internal static class ImportWorkbooks
{
    public const string ErrorHeader = "Hata";
    public const string RowHeader = "Dosyadaki Satır";

    /// <summary>İlk sayfa boş (yalnızca başlık): örnek satır unutulup aktarılmasın. Kurallar ayrı sayfada.</summary>
    public static IReadOnlyList<ExcelSheetContent> Template(
        ImportJobType type, IEnumerable<string> brands, IReadOnlyCollection<Category> categories)
    {
        var columns = ImportColumns.For(type);
        var sheets = new List<ExcelSheetContent>
        {
            new(SheetName(type), Headers(columns), [], TextColumns: [0]),
            new("Açıklama", ["Sütun", "Kural"], [.. columns.Select(c => (IReadOnlyList<string>)[c.Header, c.Rule])]),
        };
        if (type == ImportJobType.Product)
        {
            sheets.Add(new("Markalar", ["Marka"], [.. brands.Select(b => (IReadOnlyList<string>)[b])]));
            sheets.Add(new("Kategoriler", ["Kategori"], [.. Paths(categories).Select(p => (IReadOnlyList<string>)[p])]));
        }
        return sheets;
    }

    /// <summary>Aktarılmayan satırlar + hata. Şablonla aynı başlıklar: düzeltilip olduğu gibi yeniden yüklenebilir.</summary>
    public static IReadOnlyList<ExcelSheetContent> Errors(ImportJobType type, ImportReport report)
    {
        var columns = ImportColumns.For(type);
        return
        [
            new(SheetName(type),
                [.. Headers(columns), ErrorHeader, RowHeader],
                [.. report.Rejected.Select(r => (IReadOnlyList<string>)
                    [.. r.Values, Describe(r.Errors), r.Row.ToString(CultureInfo.InvariantCulture)])],
                TextColumns: [0]),
        ];
    }

    private static string Describe(IEnumerable<ImportError> errors) =>
        string.Join(" | ", errors.Select(e => e.Column is null ? e.Message : $"{e.Column}: {e.Message}"));

    private static string SheetName(ImportJobType type) => type == ImportJobType.Product ? "Ürünler" : "Fiyatlar";

    private static List<string> Headers(IEnumerable<ImportColumn> columns) => [.. columns.Select(c => c.Header)];

    /// <summary>
    /// Kayıtlı veriler, şablonla aynı başlık ve sayfa adıyla: dosya düzeltilip geri yüklenebilir.
    /// <paramref name="extraHeaders"/> yalnızca okumak içindir, aktarımda yok sayılır.
    /// </summary>
    public static ExcelSheetContent Data(
        ImportJobType type, IEnumerable<IReadOnlyList<string>> rows, params string[] extraHeaders)
    {
        var columns = ImportColumns.For(type);
        var formats = new Dictionary<int, ExcelFormat>();
        for (var i = 0; i < columns.Count; i++)
        {
            if (columns[i] == ImportColumns.Price)
            {
                formats[i] = ExcelFormat.Money;
            }
            else if (columns[i] == ImportColumns.PackSize || columns[i] == ImportColumns.VatRate)
            {
                formats[i] = ExcelFormat.Number;
            }
        }
        return new(SheetName(type), [.. Headers(columns), .. extraHeaders], [.. rows], TextColumns: [0], Formats: formats);
    }

    private static IEnumerable<string> Paths(IReadOnlyCollection<Category> categories) =>
        PathsById(categories).Values.Order(StringComparer.Create(CultureInfo.GetCultureInfo("tr-TR"), ignoreCase: true));

    /// <summary>Kategori kimliğinden "Üst > Alt" yoluna.</summary>
    public static IReadOnlyDictionary<int, string> PathsById(IReadOnlyCollection<Category> categories)
    {
        var byId = categories.ToDictionary(c => c.Id);
        return categories.ToDictionary(c => c.Id, c =>
        {
            var path = c.Name;
            var visited = new HashSet<int> { c.Id };
            for (var id = c.ParentId; id is { } parentId && visited.Add(parentId) && byId.TryGetValue(parentId, out var parent); id = parent.ParentId)
            {
                path = $"{parent.Name} {CategoryRules.PathSeparator} {path}";
            }
            return path;
        });
    }
}
