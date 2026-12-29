using System.Globalization;
using ClosedXML.Excel;
using KatalogSiparis.Application.Common.Interfaces;

namespace KatalogSiparis.Infrastructure.Excel;

/// <summary>.xlsx yazma (ClosedXML). Biçimi belirtilmeyen bütün değerler metindir.</summary>
internal sealed class ClosedXmlExcelWriter : IExcelWriter
{
    private const double MinWidth = 14;
    private const double MaxWidth = 60;
    private const string TextFormat = "@";

    public byte[] Write(IReadOnlyList<ExcelSheetContent> sheets)
    {
        ArgumentNullException.ThrowIfNull(sheets);
        using var workbook = new XLWorkbook();
        foreach (var content in sheets)
        {
            var sheet = workbook.AddWorksheet(content.Name);
            foreach (var column in content.TextColumns ?? [])
            {
                sheet.Column(column + 1).Style.NumberFormat.Format = TextFormat;
            }

            WriteRow(sheet, 1, content.Headers);
            sheet.Row(1).Style.Font.Bold = true;
            sheet.SheetView.FreezeRows(1);
            for (var i = 0; i < content.Rows.Count; i++)
            {
                WriteRow(sheet, i + 2, content.Rows[i], content.Formats);
            }

            // Genişlik karakter sayısından: AdjustToContents yazı tipi ölçer, sunucuda yazı tipi olmayabilir.
            for (var c = 0; c < content.Headers.Count; c++)
            {
                var longest = content.Rows.Select(r => c < r.Count ? r[c].Length : 0).Append(content.Headers[c].Length).Max();
                sheet.Column(c + 1).Width = Math.Clamp(longest + 2, MinWidth, MaxWidth);
            }
        }

        using var stream = new MemoryStream();
        workbook.SaveAs(stream);
        return stream.ToArray();
    }

    private static void WriteRow(
        IXLWorksheet sheet, int rowNumber, IReadOnlyList<string> values, IReadOnlyDictionary<int, ExcelFormat>? formats = null)
    {
        for (var c = 0; c < values.Count; c++)
        {
            if (values[c].Length == 0)
            {
                continue;
            }
            var cell = sheet.Cell(rowNumber, c + 1);
            if (formats is not null && formats.TryGetValue(c, out var format) && TryWriteTyped(cell, values[c], format))
            {
                continue;
            }
            cell.Style.NumberFormat.Format = TextFormat;
            // Kullanıcı hücreyi açıp Enter'a bassa da "=", "+", "-", "@" formüle dönüşmesin.
            cell.Style.IncludeQuotePrefix = values[c][0] is '=' or '+' or '-' or '@';
            cell.SetValue(values[c]);
        }
    }

    private static bool TryWriteTyped(IXLCell cell, string value, ExcelFormat format)
    {
        if (format == ExcelFormat.DateTime)
        {
            if (!DateTime.TryParse(value, CultureInfo.InvariantCulture, DateTimeStyles.None, out var date))
            {
                return false;
            }
            cell.SetValue(date);
            cell.Style.NumberFormat.Format = "dd.MM.yyyy HH:mm";
            return true;
        }

        if (!decimal.TryParse(value, NumberStyles.Number, CultureInfo.InvariantCulture, out var number))
        {
            return false;
        }
        cell.SetValue(number);
        cell.Style.NumberFormat.Format = format == ExcelFormat.Money ? "#,##0.00" : "0.##";
        if (format == ExcelFormat.Number && number == decimal.Truncate(number))
        {
            // "0.##" tam sayıda sonda ayraç bırakır ("5,").
            cell.Style.NumberFormat.Format = "0";
        }
        return true;
    }
}
