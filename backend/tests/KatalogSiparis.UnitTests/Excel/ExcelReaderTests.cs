using System.IO.Compression;
using ClosedXML.Excel;
using FluentValidation;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Infrastructure.Excel;

namespace KatalogSiparis.UnitTests.Excel;

public sealed class ExcelReaderTests
{
    private static readonly ClosedXmlExcelReader Reader = new();

    private static MemoryStream Workbook(Action<IXLWorksheet> fill)
    {
        using var workbook = new XLWorkbook();
        fill(workbook.AddWorksheet("Sayfa1"));
        var stream = new MemoryStream();
        workbook.SaveAs(stream);
        stream.Position = 0;
        return stream;
    }

    private static ExcelCell ReadCell(Action<IXLCell> fill)
    {
        using var stream = Workbook(s =>
        {
            s.Cell(1, 1).Value = "Başlık";
            s.Cell(1, 2).Value = "Dolgu";
            s.Cell(2, 2).Value = "x"; // ilk hücre boş olsa da satır atlanmasın
            fill(s.Cell(2, 1));
        });
        return Reader.Read(stream, 10).Rows.Single().Cells[0];
    }

    private static void ShouldFail(Stream stream, string message, int maxRows = 10)
    {
        var act = () => Reader.Read(stream, maxRows);
        act.Should().Throw<ValidationException>().Which.Errors.Should().ContainSingle()
            .Which.Should().Match<FluentValidation.Results.ValidationFailure>(f => f.PropertyName == "file" && f.ErrorMessage == message);
    }

    [Fact]
    public void Headers_and_rows_are_read_with_excel_row_numbers_and_blank_rows_are_skipped()
    {
        using var stream = Workbook(s =>
        {
            s.Cell(1, 1).Value = " Barkod ";
            s.Cell(1, 2).Value = "Fiyat";
            s.Cell(2, 1).Value = "A";
            s.Cell(3, 1).Value = "   ";
            s.Cell(5, 2).Value = "B";
        });

        var sheet = Reader.Read(stream, 10);

        sheet.Headers.Should().Equal("Barkod", "Fiyat");
        sheet.Rows.Select(r => r.Number).Should().Equal(2, 5);
        sheet.Rows[1].Cells.Select(c => c.Text).Should().Equal("", "B");
    }

    [Fact]
    public void Numeric_barcode_keeps_all_digits() =>
        ReadCell(c => c.Value = 8690000000012d).Should().Be(new ExcelCell("8690000000012", 8690000000012m));

    [Fact]
    public void Decimal_number_is_exact_and_uses_turkish_text() =>
        ReadCell(c => c.Value = 1234.9).Should().Be(new ExcelCell("1234,9", 1234.9m));

    [Theory]
    [InlineData("0%")]
    [InlineData("0.00%")]
    [InlineData("0.0 %")]
    public void Percent_format_is_converted_to_percent_value(string format) =>
        ReadCell(c =>
        {
            c.Value = 0.2;
            c.Style.NumberFormat.Format = format;
        }).Should().Be(new ExcelCell("%20", 20m, IsPercent: true));

    [Fact]
    public void Text_cell_has_no_number_even_if_it_looks_numeric() =>
        ReadCell(c => c.SetValue("0123")).Should().Be(new ExcelCell("0123"));

    [Fact]
    public void Formula_without_saved_result_is_not_calculated() =>
        ReadCell(c => c.FormulaA1 = "1+1").Should().Be(ExcelCell.Empty);

    [Fact]
    public void Formula_uses_result_saved_by_excel()
    {
        // Kayıtlı sonuç bilerek yanlış (99): formül çalıştırılsaydı 2 okunurdu.
        using var stream = Workbook(s =>
        {
            s.Cell(1, 1).Value = "Fiyat";
            s.Cell(2, 1).Value = 7;
        });
        EditEntry(stream, "xl/worksheets/sheet1.xml", xml =>
        {
            var changed = xml.Replace(":v>7</", ":v>99</", StringComparison.Ordinal).Replace("<v>7</v>", "<v>99</v>", StringComparison.Ordinal);
            var at = changed.IndexOf("v>99</", StringComparison.Ordinal);
            var open = changed.LastIndexOf('<', at);
            var prefix = changed[(open + 1)..at];
            return changed.Insert(open, $"<{prefix}f>1+1</{prefix}f>");
        });

        Reader.Read(stream, 10).Rows.Single().Cells[0].Should().Be(new ExcelCell("99", 99m));
    }

    [Fact]
    public void Row_limit_is_inclusive()
    {
        static MemoryStream WithRows(int count) => Workbook(s =>
        {
            s.Cell(1, 1).Value = "Barkod";
            for (var i = 0; i < count; i++)
            {
                s.Cell(i + 2, 1).Value = "x";
            }
        });

        using var exact = WithRows(3);
        Reader.Read(exact, 3).Rows.Should().HaveCount(3);
        using var over = WithRows(4);
        ShouldFail(over, ClosedXmlExcelReader.TooManyRowsMessage(3), maxRows: 3);
    }

    [Fact]
    public void Missing_header_and_too_many_columns_are_rejected()
    {
        using var empty = Workbook(_ => { });
        ShouldFail(empty, ClosedXmlExcelReader.NoHeaderMessage);
        using var wide = Workbook(s => s.Cell(1, ClosedXmlExcelReader.MaxColumns + 1).Value = "x");
        ShouldFail(wide, ClosedXmlExcelReader.TooManyColumnsMessage);
    }

    [Fact]
    public void Corrupt_or_foreign_files_are_rejected()
    {
        using var garbage = new MemoryStream([0x50, 0x4B, 3, 4, 1, 2, 3]);
        ShouldFail(garbage, ClosedXmlExcelReader.UnreadableMessage);
        using var otherZip = Zip(("not.txt", 10));
        ShouldFail(otherZip, ClosedXmlExcelReader.UnreadableMessage);
    }

    [Fact]
    public void Zip_bomb_is_rejected_by_real_uncompressed_size()
    {
        using var bomb = Zip(("xl/a.xml", 30 * 1024 * 1024), ("xl/b.xml", 30 * 1024 * 1024));
        bomb.Length.Should().BeLessThan(1024 * 1024, "sıkıştırılmış hali yükleme sınırının çok altında");
        ShouldFail(bomb, ClosedXmlExcelReader.TooBigContentMessage);
    }

    private static MemoryStream Zip(params (string Name, int Size)[] entries)
    {
        var stream = new MemoryStream();
        using (var zip = new ZipArchive(stream, ZipArchiveMode.Create, leaveOpen: true))
        {
            foreach (var (name, size) in entries)
            {
                using var entry = zip.CreateEntry(name).Open();
                entry.Write(new byte[size]);
            }
        }
        stream.Position = 0;
        return stream;
    }

    private static void EditEntry(MemoryStream stream, string name, Func<string, string> edit)
    {
        using (var zip = new ZipArchive(stream, ZipArchiveMode.Update, leaveOpen: true))
        {
            var entry = zip.GetEntry(name)!;
            string xml;
            using (var reader = new StreamReader(entry.Open()))
            {
                xml = reader.ReadToEnd();
            }
            entry.Delete();
            using var writer = new StreamWriter(zip.CreateEntry(name).Open());
            writer.Write(edit(xml));
        }
        stream.Position = 0;
    }
}
