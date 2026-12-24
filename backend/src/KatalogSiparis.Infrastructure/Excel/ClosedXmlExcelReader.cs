using System.Globalization;
using System.IO.Compression;
using ClosedXML.Excel;
using FluentValidation;
using FluentValidation.Results;
using KatalogSiparis.Application.Common.Interfaces;

namespace KatalogSiparis.Infrastructure.Excel;

/// <summary>.xlsx okuma (ClosedXML). Dosya güvenilmezdir: önce zip içeriği sınırla açılır, formüller hesaplanmaz.</summary>
internal sealed class ClosedXmlExcelReader : IExcelReader
{
    /// <summary>Zip bombasına karşı: açılmış toplam içerik.</summary>
    public const long MaxUncompressedBytes = 50 * 1024 * 1024;
    public const int MaxEntries = 1000;
    public const int MaxColumns = 50;

    public const string UnreadableMessage = "Excel dosyası okunamadı; dosya bozuk veya şifreli olabilir.";
    public const string TooBigContentMessage = "Excel dosyasının içeriği çok büyük; gereksiz sayfa, görsel ve biçimleri silin.";
    public const string NoHeaderMessage = "Excel dosyasının ilk satırında sütun başlıkları olmalıdır.";
    public const string TooManyColumnsMessage = "Excel dosyasında çok fazla sütun var; şablondaki sütunları kullanın.";

    private static readonly CultureInfo Turkish = CultureInfo.GetCultureInfo("tr-TR");

    public static string TooManyRowsMessage(int maxRows) =>
        $"Excel dosyasında en fazla {maxRows.ToString("N0", Turkish)} satır olabilir; dosyayı bölerek yükleyin.";

    public ExcelSheet Read(Stream content, int maxRows)
    {
        ArgumentNullException.ThrowIfNull(content);
        EnsureSafeSize(content);
        content.Position = 0;
        try
        {
            using var workbook = new XLWorkbook(content, new LoadOptions { RecalculateAllFormulas = false });
            return ReadSheet(workbook.Worksheet(1), maxRows);
        }
        catch (Exception ex) when (ex is not (ValidationException or OutOfMemoryException))
        {
            // Bozuk dosyada kitaplık türü belirsiz hatalar verir; hepsi dosyanın sorunudur.
            throw Invalid(UnreadableMessage);
        }
    }

    /// <summary>Boyut zip başlığındaki beyandan değil, gerçekten açılarak sayılır.</summary>
    private static void EnsureSafeSize(Stream content)
    {
        try
        {
            using var zip = new ZipArchive(content, ZipArchiveMode.Read, leaveOpen: true);
            if (zip.Entries.Count > MaxEntries)
            {
                throw Invalid(TooBigContentMessage);
            }

            var buffer = new byte[81920];
            long total = 0;
            foreach (var entry in zip.Entries)
            {
                using var stream = entry.Open();
                int read;
                while ((read = stream.Read(buffer)) > 0)
                {
                    total += read;
                    if (total > MaxUncompressedBytes)
                    {
                        throw Invalid(TooBigContentMessage);
                    }
                }
            }
        }
        // ArgumentException: yüklenen dosyanın akışı, bozuk zip dizinindeki geçersiz konuma gidilince bunu fırlatır.
        catch (Exception ex) when (ex is InvalidDataException or IOException or NotSupportedException or ArgumentException)
        {
            throw Invalid(UnreadableMessage);
        }
    }

    private static ExcelSheet ReadSheet(IXLWorksheet sheet, int maxRows)
    {
        var columnCount = sheet.Row(1).LastCellUsed(XLCellsUsedOptions.Contents)?.Address.ColumnNumber ?? 0;
        if (columnCount == 0)
        {
            throw Invalid(NoHeaderMessage);
        }
        if (columnCount > MaxColumns)
        {
            throw Invalid(TooManyColumnsMessage);
        }

        var headers = Enumerable.Range(1, columnCount).Select(c => ToCell(sheet.Cell(1, c)).Text).ToList();
        var rows = new List<ExcelRow>();
        foreach (var row in sheet.RowsUsed(XLCellsUsedOptions.Contents))
        {
            if (row.RowNumber() == 1)
            {
                continue;
            }
            var cells = Enumerable.Range(1, columnCount).Select(c => ToCell(row.Cell(c))).ToList();
            if (cells.TrueForAll(c => c.Text.Length == 0))
            {
                continue;
            }
            if (rows.Count == maxRows)
            {
                throw Invalid(TooManyRowsMessage(maxRows));
            }
            rows.Add(new ExcelRow(row.RowNumber(), cells));
        }
        return new ExcelSheet(headers, rows);
    }

    private static ExcelCell ToCell(IXLCell cell)
    {
        // Formülde Excel'in dosyaya kaydettiği sonuç; formül burada çalıştırılmaz.
        var value = cell.HasFormula ? cell.CachedValue : cell.Value;
        if (value.IsBlank)
        {
            return ExcelCell.Empty;
        }
        if (!value.IsNumber)
        {
            return new ExcelCell(value.ToString(Turkish).Trim());
        }

        decimal number;
        try
        {
            number = (decimal)value.GetNumber();
        }
        catch (OverflowException)
        {
            return new ExcelCell(value.ToString(Turkish));
        }

        var isPercent = IsPercentFormat(cell);
        if (isPercent)
        {
            number *= 100;
        }
        var text = number.ToString("0.############################", Turkish);
        return new ExcelCell(isPercent ? "%" + text : text, number, isPercent);
    }

    private static bool IsPercentFormat(IXLCell cell)
    {
        var format = cell.Style.NumberFormat;
        return format.NumberFormatId is 9 or 10 || format.Format.Contains('%', StringComparison.Ordinal);
    }

    private static ValidationException Invalid(string message) => new([new ValidationFailure("file", message)]);
}
