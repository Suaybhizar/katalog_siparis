using ClosedXML.Excel;
using KatalogSiparis.Application.Common.Interfaces;

namespace KatalogSiparis.Infrastructure.Excel;

/// <summary>.xlsx yazma (ClosedXML). Bütün değerler metindir.</summary>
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
                WriteRow(sheet, i + 2, content.Rows[i]);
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

    private static void WriteRow(IXLWorksheet sheet, int rowNumber, IReadOnlyList<string> values)
    {
        for (var c = 0; c < values.Count; c++)
        {
            if (values[c].Length == 0)
            {
                continue;
            }
            var cell = sheet.Cell(rowNumber, c + 1);
            cell.Style.NumberFormat.Format = TextFormat;
            // Kullanıcı hücreyi açıp Enter'a bassa da "=", "+", "-", "@" formüle dönüşmesin.
            cell.Style.IncludeQuotePrefix = values[c][0] is '=' or '+' or '-' or '@';
            cell.SetValue(values[c]);
        }
    }
}
