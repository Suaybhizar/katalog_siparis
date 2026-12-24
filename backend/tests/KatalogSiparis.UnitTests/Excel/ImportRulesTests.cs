using System.Globalization;
using FluentValidation;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.DataImport;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Excel;

namespace KatalogSiparis.UnitTests.Excel;

public sealed class ImportRulesTests
{
    private static ExcelCell Text(string text) => new(text);
    private static ExcelCell Number(string value) => new(value, decimal.Parse(value, CultureInfo.InvariantCulture));
    private static ExcelCell Percent(int value) => new("%" + value, value, IsPercent: true);

    // ---------- Fiyat ----------

    [Theory]
    [InlineData("1.234,56", "1234.56")]
    [InlineData("1234,5", "1234.5")]
    [InlineData("89,90", "89.90")]
    [InlineData("89.90", "89.90")]
    [InlineData("89.9", "89.9")]
    [InlineData("1.234.567", "1234567")]
    [InlineData("100", "100")]
    [InlineData("₺ 1.234,56", "1234.56")]
    [InlineData("89,90 TL", "89.90")]
    public void Price_text_is_parsed(string text, string expected) =>
        ImportCells.Price(Text(text)).Should().Be(new Parsed<decimal>(decimal.Parse(expected, CultureInfo.InvariantCulture), null));

    [Theory]
    [InlineData("1.234")]
    [InlineData("12.500")]
    public void Ambiguous_price_is_an_error_not_a_guess(string text) =>
        ImportCells.Price(Text(text)).Error.Should().Be(ImportCells.AmbiguousPriceMessage(text));

    [Theory]
    [InlineData("1,234.56")]
    [InlineData("12.34.56")]
    [InlineData("-5")]
    [InlineData("beş")]
    [InlineData("#REF!")]
    [InlineData("99999999999999999999999999999999999")]
    public void Unreadable_price_is_an_error(string text) =>
        ImportCells.Price(Text(text)).Error.Should().Be(ImportCells.PriceMessage);

    [Fact]
    public void Numeric_price_allows_two_decimals_only()
    {
        ImportCells.Price(Number("1234.5")).Value.Should().Be(1234.5m);
        ImportCells.Price(Number("1.005")).Error.Should().Be(ImportCells.PriceScaleMessage);
        ImportCells.Price(Text("1,005")).Error.Should().Be(ImportCells.PriceScaleMessage);
        ImportCells.Price(Percent(20)).Error.Should().Be(ImportCells.PriceMessage);
    }

    // ---------- KDV, koli, barkod ----------

    [Fact]
    public void Vat_accepts_number_percent_cell_and_text()
    {
        ImportCells.VatRate(Number("20")).Value.Should().Be(20m);
        ImportCells.VatRate(Percent(20)).Value.Should().Be(20m);
        ImportCells.VatRate(Text("%20")).Value.Should().Be(20m);
        ImportCells.VatRate(Text("20 %")).Value.Should().Be(20m);
        ImportCells.VatRate(Number("0")).Should().Be(new Parsed<decimal>(0m, null));
    }

    [Fact]
    public void Vat_out_of_range_or_fractional_is_an_error()
    {
        foreach (var cell in new[] { Number("0.2"), Number("101"), Number("-1"), Number("8.5"), Text("yirmi") })
        {
            ImportCells.VatRate(cell).Error.Should().Be(ImportCells.VatMessage);
        }
    }

    [Fact]
    public void Pack_size_must_be_an_integer()
    {
        ImportCells.PackSize(Number("12")).Value.Should().Be(12);
        ImportCells.PackSize(Text("12")).Value.Should().Be(12);
        foreach (var cell in new[] { Number("1.5"), Percent(12), Text("12 adet"), Number("99999999999") })
        {
            ImportCells.PackSize(cell).Error.Should().Be(ImportCells.IntegerMessage);
        }
    }

    [Fact]
    public void Barcode_can_be_text_or_number_but_not_a_rounded_number()
    {
        ImportCells.Barcode(Text("0012")).Value.Should().Be("0012");
        ImportCells.Barcode(Number("8690000000012")).Value.Should().Be("8690000000012");
        ImportCells.Barcode(Number("1234567890123456")).Error.Should().Be(ImportCells.LongBarcodeMessage);
        ImportCells.Barcode(Number("12.5")).Error.Should().Be(ImportCells.BarcodeMessage);
    }

    [Fact]
    public void Empty_cells_are_required_errors()
    {
        ImportCells.Text(ExcelCell.Empty).Error.Should().Be(ImportCells.RequiredMessage);
        ImportCells.Barcode(ExcelCell.Empty).Error.Should().Be(ImportCells.RequiredMessage);
        ImportCells.PackSize(ExcelCell.Empty).Error.Should().Be(ImportCells.RequiredMessage);
        ImportCells.VatRate(ExcelCell.Empty).Error.Should().Be(ImportCells.RequiredMessage);
        ImportCells.Price(ExcelCell.Empty).Error.Should().Be(ImportCells.RequiredMessage);
    }

    // ---------- Marka ve kategori ----------

    private static readonly Category[] Categories =
    [
        new() { Id = 1, Name = "Cilt" },
        new() { Id = 2, Name = "Saç" },
        new() { Id = 3, Name = "Bakım", ParentId = 1 },
        new() { Id = 4, Name = "Bakım", ParentId = 2 },
        new() { Id = 5, Name = "Maske", ParentId = 4 },
        new() { Id = 6, Name = "Parfüm" },
        new() { Id = 7, Name = "Parfüm", ParentId = 1 },
    ];

    private static readonly CatalogLookup Lookup = new([new Brand { Id = 9, Name = "Bioxcin" }], Categories);

    [Theory]
    [InlineData("BIOXCIN")]
    [InlineData("  bioxcin ")]
    [InlineData("BİOXCİN")]
    public void Brand_matches_case_insensitively(string name) => Lookup.Brand(name).Value.Should().Be(9);

    [Fact]
    public void Unknown_brand_and_category_are_errors()
    {
        Lookup.Brand("Bioxin").Error.Should().Contain("Bioxin");
        Lookup.Category("Oje").Error.Should().Contain("Oje");
        Lookup.Category("Cilt > Maske").Error.Should().NotBeNull();
        Lookup.Category("Cilt >").Error.Should().NotBeNull();
    }

    [Theory]
    [InlineData("cilt", 1)]
    [InlineData("Maske", 5)]
    [InlineData("SAÇ>BAKIM", 4)]
    [InlineData("Bakım > Maske", 5)]
    [InlineData("Saç > Bakım > Maske", 5)]
    [InlineData("Parfüm", 6)] // tam yol eşleşmesi önce: üst kategori
    [InlineData("Cilt > Parfüm", 7)]
    public void Category_matches_by_name_or_path(string name, int id) => Lookup.Category(name).Value.Should().Be(id);

    [Fact]
    public void Ambiguous_category_asks_for_path() => Lookup.Category("Bakım").Error.Should().Contain("Üst > Alt");

    // ---------- Sütunlar ----------

    [Fact]
    public void Columns_are_found_by_name_in_any_order_and_extra_columns_are_ignored() =>
        ImportColumns.Locate(ImportColumns.ListPrice, ["Not", "FİYAT", " barkod "]).Should().Equal(2, 1);

    [Fact]
    public void Missing_and_repeated_columns_reject_the_file()
    {
        FluentActions.Invoking(() => ImportColumns.Locate(ImportColumns.Product, ["Barkod", "Marka"]))
            .Should().Throw<ValidationException>().Which.Errors.Single().ErrorMessage.Should().Contain("Ürün Adı").And.NotContain("Marka,");
        FluentActions.Invoking(() => ImportColumns.Locate(ImportColumns.ListPrice, ["Barkod", "Fiyat", "Fiyat (KDV hariç)"]))
            .Should().Throw<ValidationException>();
    }

    // ---------- Şablon ve rapor ----------

    [Theory]
    [InlineData(ImportJobType.Product)]
    [InlineData(ImportJobType.Price)]
    public void Template_has_required_headers_and_no_rows(ImportJobType type)
    {
        var bytes = new ClosedXmlExcelWriter().Write(ImportWorkbooks.Template(type, ["Bioxcin"], Categories));

        var sheet = new ClosedXmlExcelReader().Read(new MemoryStream(bytes), 10);

        sheet.Rows.Should().BeEmpty();
        ImportColumns.Locate(ImportColumns.For(type), sheet.Headers).Should().HaveCount(sheet.Headers.Count);
    }

    [Fact]
    public void Template_lists_category_paths_that_the_lookup_accepts()
    {
        var paths = ImportWorkbooks.Template(ImportJobType.Product, [], Categories)
            .Single(s => s.Name == "Kategoriler").Rows.Select(r => r[0]).ToList();

        paths.Should().HaveCount(Categories.Length).And.Contain("Saç > Bakım > Maske");
        paths.Should().AllSatisfy(p => Lookup.Category(p).Error.Should().BeNull());
    }

    [Fact]
    public void Error_report_keeps_original_values_and_can_be_uploaded_again()
    {
        var report = new ImportReport(0, 0, 0, null, null,
            [new(7, ["8690000000012", "1.234"], [new("Fiyat (KDV hariç)", "belirsiz"), new(null, "genel")])]);

        var stored = ImportReport.FromJson(report.ToJson());
        var bytes = new ClosedXmlExcelWriter().Write(ImportWorkbooks.Errors(ImportJobType.Price, stored));
        var sheet = new ClosedXmlExcelReader().Read(new MemoryStream(bytes), 10);

        ImportColumns.Locate(ImportColumns.ListPrice, sheet.Headers).Should().Equal(0, 1);
        sheet.Rows.Single().Cells.Select(c => c.Text)
            .Should().Equal("8690000000012", "1.234", "Fiyat (KDV hariç): belirsiz | genel", "7");
    }

    [Fact]
    public void Missing_report_json_is_an_empty_report() => ImportReport.FromJson(null).Should().Be(ImportReport.Empty);
}
