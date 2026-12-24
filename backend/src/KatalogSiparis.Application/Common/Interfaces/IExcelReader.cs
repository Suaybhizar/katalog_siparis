namespace KatalogSiparis.Application.Common.Interfaces;

/// <summary>
/// Hücre. <paramref name="Text"/> okunur hali (sayı "1234,5", yüzde biçimli 0,2 "%20"); <paramref name="Number"/> hücre
/// gerçekten sayıysa dolu. Yüzde biçimli hücrede Number yüzde değeridir (0,2 → 20) ve <paramref name="IsPercent"/> true.
/// </summary>
public sealed record ExcelCell(string Text, decimal? Number = null, bool IsPercent = false)
{
    public static readonly ExcelCell Empty = new("");
}

/// <summary><paramref name="Number"/> Excel'de görünen satır numarası. Hücre sayısı başlık sayısına eşittir.</summary>
public sealed record ExcelRow(int Number, IReadOnlyList<ExcelCell> Cells);

public sealed record ExcelSheet(IReadOnlyList<string> Headers, IReadOnlyList<ExcelRow> Rows);

/// <summary>Kullanıcının yüklediği .xlsx dosyasını okur. Dosya güvenilmezdir; formüller çalıştırılmaz.</summary>
public interface IExcelReader
{
    /// <summary>
    /// İlk sayfayı okur: 1. satır başlık, tamamen boş satırlar atlanır. Dosya bozuksa, açılmış içerik sınırı veya
    /// <paramref name="maxRows"/> aşılırsa "file" alanında <see cref="FluentValidation.ValidationException"/> (400).
    /// </summary>
    ExcelSheet Read(Stream content, int maxRows);
}
