namespace KatalogSiparis.Application.Common.Interfaces;

/// <summary>
/// Yazılacak sayfa. Değerler her zaman metin olarak yazılır: "=" ile başlayan değer formüle dönüşmez.
/// <paramref name="TextColumns"/>: tamamı metin biçimli sütunlar (0'dan); sonradan yazılan barkodda baştaki sıfır korunur.
/// </summary>
public sealed record ExcelSheetContent(
    string Name,
    IReadOnlyList<string> Headers,
    IReadOnlyList<IReadOnlyList<string>> Rows,
    IReadOnlyCollection<int>? TextColumns = null);

/// <summary>Şablon ve hata raporu için .xlsx üretir.</summary>
public interface IExcelWriter
{
    byte[] Write(IReadOnlyList<ExcelSheetContent> sheets);
}
