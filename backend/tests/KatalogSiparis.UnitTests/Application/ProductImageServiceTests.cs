using FluentValidation;
using KatalogSiparis.Application.Products;

namespace KatalogSiparis.UnitTests.Application;

public sealed class ProductImageServiceTests
{
    private static readonly byte[] Jpeg = [0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4, 5, 6, 7, 8];
    private static readonly byte[] Png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4];
    private static readonly byte[] WebP = [.. "RIFF"u8, 9, 0, 0, 0, .. "WEBP"u8];

    private static byte[] Sample(string name) => name switch { "jpg" => Jpeg, "png" => Png, _ => WebP };

    [Theory]
    [InlineData("jpg", ".jpg", "image/jpeg")]
    [InlineData("png", ".png", "image/png")]
    [InlineData("webp", ".webp", "image/webp")]
    public void Format_is_detected_from_leading_bytes(string sample, string extension, string contentType) =>
        ProductImageService.DetectFormat(Sample(sample)).Should().Be(new ProductImageFormat(extension, contentType));

    [Theory]
    [InlineData("")]
    [InlineData("FFD8")]
    [InlineData("89504E470D0A1A")]
    [InlineData("474946383961010001000000")] // GIF89a
    [InlineData("524946460900000057415645")] // RIFF + WAVE
    [InlineData("5249464609000000574542")] // WEBP'in son baytı eksik
    public void Unknown_or_truncated_signature_is_rejected(string hex) =>
        ProductImageService.DetectFormat(Convert.FromHexString(hex)).Should().BeNull();

    [Theory]
    [InlineData("jpg", ".JPG", "image/jpeg", ".jpg")]
    [InlineData("jpg", ".jpeg", "IMAGE/JPEG", ".jpg")]
    [InlineData("png", ".PNG", "image/png; charset=binary", ".png")]
    [InlineData("webp", ".webp", "image/webp", ".webp")]
    public async Task Matching_file_is_accepted_and_stream_is_rewound(
        string sample, string extension, string contentType, string expected)
    {
        using var content = new MemoryStream(Sample(sample));

        var format = await ProductImageService.ValidateAsync(new(content, content.Length, extension, contentType));

        format.Extension.Should().Be(expected);
        content.Position.Should().Be(0);
    }

    [Theory]
    [InlineData("jpg", ".png", "image/jpeg")]
    [InlineData("jpg", ".jpg", "image/png")]
    [InlineData("png", ".jpg", "image/jpeg")]
    [InlineData("jpg", "", "image/jpeg")]
    [InlineData("jpg", ".jpg", null)]
    [InlineData("jpg", ".gif", "image/gif")]
    public async Task Mismatched_type_is_rejected(string sample, string extension, string? contentType)
    {
        using var content = new MemoryStream(Sample(sample));

        await ShouldFailAsync(new(content, content.Length, extension, contentType), ProductImageService.UnsupportedMessage);
    }

    [Fact]
    public async Task Size_limit_is_inclusive()
    {
        using var content = new MemoryStream(Jpeg);
        var upload = new ProductImageUpload(content, 2_097_152, ".jpg", "image/jpeg");

        (await ProductImageService.ValidateAsync(upload)).Extension.Should().Be(".jpg");
        await ShouldFailAsync(upload with { Length = 2_097_153 }, ProductImageService.TooLargeMessage);
    }

    [Fact]
    public async Task Missing_or_empty_file_is_rejected()
    {
        await ShouldFailAsync(null, ProductImageService.RequiredMessage);
        await ShouldFailAsync(new(Stream.Null, 0, ".jpg", "image/jpeg"), ProductImageService.RequiredMessage);
    }

    private static async Task ShouldFailAsync(ProductImageUpload? upload, string message)
    {
        var act = () => ProductImageService.ValidateAsync(upload);

        var error = (await act.Should().ThrowAsync<ValidationException>()).Which.Errors.Should().ContainSingle().Which;
        error.PropertyName.Should().Be("file");
        error.ErrorMessage.Should().Be(message);
    }
}
