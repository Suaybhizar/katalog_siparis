using FluentValidation;
using KatalogSiparis.Application.DataImport;

namespace KatalogSiparis.UnitTests.Excel;

public sealed class ExcelUploadTests
{
    private static readonly byte[] ZipHeader = [0x50, 0x4B, 3, 4, 0];

    private static ExcelUpload Upload(
        byte[]? bytes = null, string name = "liste.xlsx", string? type = ExcelUpload.ExcelContentType, long? length = null) =>
        new(new MemoryStream(bytes ?? ZipHeader), length ?? (bytes ?? ZipHeader).Length, name, type);

    private static async Task ShouldFailAsync(ExcelUpload? upload, string message) =>
        (await FluentActions.Awaiting(() => ExcelUpload.ValidateAsync(upload)).Should().ThrowAsync<ValidationException>())
            .Which.Errors.Should().ContainSingle().Which.ErrorMessage.Should().Be(message);

    [Fact]
    public async Task Valid_file_passes_and_stream_is_rewound()
    {
        var upload = Upload(name: "LISTE.XLSX", length: ExcelUpload.MaxFileBytes);
        (await ExcelUpload.ValidateAsync(upload)).Content.Position.Should().Be(0);
    }

    [Fact]
    public async Task Invalid_files_are_rejected()
    {
        await ShouldFailAsync(null, ExcelUpload.RequiredMessage);
        await ShouldFailAsync(Upload([]), ExcelUpload.RequiredMessage);
        await ShouldFailAsync(Upload(length: ExcelUpload.MaxFileBytes + 1), ExcelUpload.TooLargeMessage);
        await ShouldFailAsync(Upload(name: "liste.xls"), ExcelUpload.UnsupportedMessage);
        await ShouldFailAsync(Upload(name: "liste.xlsm"), ExcelUpload.UnsupportedMessage);
        await ShouldFailAsync(Upload(type: "text/csv"), ExcelUpload.UnsupportedMessage);
        await ShouldFailAsync(Upload("Barkod;Ad"u8.ToArray()), ExcelUpload.UnsupportedMessage);
        await ShouldFailAsync(Upload([0x50, 0x4B]), ExcelUpload.UnsupportedMessage);
    }

    [Theory]
    [InlineData(@"C:\gizli\liste.xlsx", "liste.xlsx")]
    [InlineData("../../liste.xlsx", "liste.xlsx")]
    [InlineData("li\nste.xlsx", "liste.xlsx")]
    public void File_name_is_cleaned(string input, string expected) =>
        ExcelUpload.CleanFileName(input).Should().Be(expected);

    [Fact]
    public void Long_file_name_keeps_extension() =>
        ExcelUpload.CleanFileName(new string('a', 400) + ".xlsx").Should().HaveLength(260).And.EndWith(".xlsx");
}
