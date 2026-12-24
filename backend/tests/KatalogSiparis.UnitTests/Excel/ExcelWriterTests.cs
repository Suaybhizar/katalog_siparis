using ClosedXML.Excel;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Infrastructure.Excel;

namespace KatalogSiparis.UnitTests.Excel;

public sealed class ExcelWriterTests
{
    [Fact]
    public void Values_are_written_as_text_and_never_become_formulas()
    {
        var bytes = new ClosedXmlExcelWriter().Write(
            [new("Ürünler", ["Barkod", "Ad"], [["0012", "=1+1"], ["", "@SUM(A1)"]])]);

        using var workbook = new XLWorkbook(new MemoryStream(bytes));
        var sheet = workbook.Worksheet("Ürünler");
        sheet.Cell("A2").Value.Should().Be((XLCellValue)"0012");
        sheet.Cell("B2").HasFormula.Should().BeFalse();
        sheet.Cell("B2").Value.Should().Be((XLCellValue)"=1+1");
        sheet.Cell("B2").Style.IncludeQuotePrefix.Should().BeTrue();
        sheet.Cell("A3").Value.IsBlank.Should().BeTrue();
    }

    [Fact]
    public void Text_columns_apply_to_cells_the_user_fills_later()
    {
        var bytes = new ClosedXmlExcelWriter().Write([new("S", ["Barkod", "Fiyat"], [], TextColumns: [0])]);

        using var workbook = new XLWorkbook(new MemoryStream(bytes));
        workbook.Worksheet(1).Cell("A500").Style.NumberFormat.Format.Should().Be("@");
        workbook.Worksheet(1).Cell("B500").Style.NumberFormat.Format.Should().NotBe("@");
    }

    [Fact]
    public void Written_file_can_be_read_back()
    {
        var bytes = new ClosedXmlExcelWriter().Write(
            [new("S", ["Barkod", "Hata"], [["8690000000012", "Türkçe ğüşiöç"]]), new("Açıklama", ["X"], [])]);

        var sheet = new ClosedXmlExcelReader().Read(new MemoryStream(bytes), 10);

        sheet.Headers.Should().Equal("Barkod", "Hata");
        sheet.Rows.Single().Cells.Select(c => c.Text).Should().Equal("8690000000012", "Türkçe ğüşiöç");
    }
}
