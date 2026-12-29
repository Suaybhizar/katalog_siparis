namespace KatalogSiparis.Application.Common.Interfaces;

/// <summary>
/// Yazılacak sayfa. Değerler metin olarak yazılır: "=" ile başlayan değer formüle dönüşmez.
/// <paramref name="TextColumns"/>: tamamı metin biçimli sütunlar (0'dan); sonradan yazılan barkodda baştaki sıfır korunur.
/// <paramref name="Formats"/>: sayı veya tarih olarak yazılacak sütunlar; değer değişmez kültürde (1234.5, 2026-12-29T14:30:00)
/// verilir. Sayıya çevrilemeyen değer (ör. boş) metin kalır.
/// </summary>
public sealed record ExcelSheetContent(
    string Name,
    IReadOnlyList<string> Headers,
    IReadOnlyList<IReadOnlyList<string>> Rows,
    IReadOnlyCollection<int>? TextColumns = null,
    IReadOnlyDictionary<int, ExcelFormat>? Formats = null);

public enum ExcelFormat
{
    /// <summary>Adet, oran: gereksiz sıfır yok.</summary>
    Number,

    /// <summary>1.234,56 (ayraçlar Excel'in diline göre).</summary>
    Money,

    DateTime,
}

/// <summary>Şablon, hata raporu ve veri indirme için .xlsx üretir.</summary>
public interface IExcelWriter
{
    byte[] Write(IReadOnlyList<ExcelSheetContent> sheets);
}
