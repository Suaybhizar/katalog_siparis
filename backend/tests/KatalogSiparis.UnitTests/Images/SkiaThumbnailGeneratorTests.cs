using System.Buffers.Binary;
using KatalogSiparis.Infrastructure.Images;
using Microsoft.Extensions.Logging.Abstractions;
using SkiaSharp;

namespace KatalogSiparis.UnitTests.Images;

public sealed class SkiaThumbnailGeneratorTests
{
    private static readonly SkiaThumbnailGenerator Generator = new(NullLogger<SkiaThumbnailGenerator>.Instance);

    // Sol yarı kırmızı, sağ yarı mavi: döndürme yönü renkten anlaşılır.
    private static byte[] Image(int width, int height, SKEncodedImageFormat format)
    {
        using var surface = SKSurface.Create(new SKImageInfo(width, height));
        surface.Canvas.Clear(SKColors.Blue);
        using var red = new SKPaint();
        red.Color = SKColors.Red;
        surface.Canvas.DrawRect(0, 0, width / 2f, height, red);
        using var image = surface.Snapshot();
        using var data = image.Encode(format, 95);
        return data.ToArray();
    }

    private static SKBitmap Thumbnail(byte[] image)
    {
        var bytes = Generator.Create(image);
        bytes.Should().NotBeNull();
        using var data = SKData.CreateCopy(bytes);
        using var codec = SKCodec.Create(data);
        codec.EncodedFormat.Should().Be(SKEncodedImageFormat.Webp);
        return SKBitmap.Decode(bytes);
    }

    [Theory]
    [InlineData(1600, 800, 320, 160)]
    [InlineData(800, 1600, 160, 320)]
    [InlineData(100, 50, 100, 50)] // büyütülmez
    [InlineData(5000, 2, 320, 1)]
    public void Fits_into_max_side_and_keeps_ratio(int width, int height, int expectedWidth, int expectedHeight)
    {
        foreach (var format in new[] { SKEncodedImageFormat.Jpeg, SKEncodedImageFormat.Png, SKEncodedImageFormat.Webp })
        {
            using var thumbnail = Thumbnail(Image(width, height, format));
            (thumbnail.Width, thumbnail.Height).Should().Be((expectedWidth, expectedHeight), format.ToString());
        }
    }

    [Fact]
    public void Transparent_png_stays_transparent()
    {
        using var surface = SKSurface.Create(new SKImageInfo(400, 400));
        surface.Canvas.Clear(SKColors.Transparent);
        using var image = surface.Snapshot();
        using var data = image.Encode(SKEncodedImageFormat.Png, 100);

        using var thumbnail = Thumbnail(data.ToArray());

        thumbnail.GetPixel(10, 10).Alpha.Should().Be(0);
    }

    // Kırmızı yarının döndürüldükten sonra olması gereken yer (oran olarak x, y).
    [Theory]
    [InlineData(1, 320, 160, 0.25, 0.5)]
    [InlineData(2, 320, 160, 0.75, 0.5)]
    [InlineData(3, 320, 160, 0.75, 0.5)]
    [InlineData(4, 320, 160, 0.25, 0.5)]
    [InlineData(5, 160, 320, 0.5, 0.25)]
    [InlineData(6, 160, 320, 0.5, 0.25)] // telefonun dik fotoğrafı
    [InlineData(7, 160, 320, 0.5, 0.75)]
    [InlineData(8, 160, 320, 0.5, 0.75)]
    public void Exif_orientation_is_applied(int orientation, int width, int height, double redX, double redY)
    {
        using var thumbnail = Thumbnail(WithOrientation(Image(1600, 800, SKEncodedImageFormat.Jpeg), orientation));

        (thumbnail.Width, thumbnail.Height).Should().Be((width, height));
        var red = thumbnail.GetPixel((int)(width * redX), (int)(height * redY));
        var blue = thumbnail.GetPixel((int)(width * (1 - redX)), (int)(height * (1 - redY)));
        red.Red.Should().BeGreaterThan(200);
        blue.Blue.Should().BeGreaterThan(200);
    }

    [Fact]
    public void Corrupt_or_truncated_images_give_null()
    {
        Generator.Create([]).Should().BeNull();
        Generator.Create([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]).Should().BeNull();
        Generator.Create(Image(800, 800, SKEncodedImageFormat.Png)[..200]).Should().BeNull();
    }

    [Fact]
    public void Huge_dimensions_are_rejected_before_decoding()
    {
        // 1x1 PNG'nin başlığı 20000x20000 (400 MP) olarak değiştirilir; CRC de güncellenir.
        var png = Image(1, 1, SKEncodedImageFormat.Png);
        BinaryPrimitives.WriteInt32BigEndian(png.AsSpan(16), 20_000);
        BinaryPrimitives.WriteInt32BigEndian(png.AsSpan(20), 20_000);
        BinaryPrimitives.WriteUInt32BigEndian(png.AsSpan(29), Crc32(png.AsSpan(12, 17)));
        using (var data = SKData.CreateCopy(png))
        using (var codec = SKCodec.Create(data))
        {
            codec.Info.Width.Should().Be(20_000, "başlık geçerli olmalı, yoksa test başka nedenle geçer");
        }

        Generator.Create(png).Should().BeNull();
    }

    private static byte[] WithOrientation(byte[] jpeg, int orientation)
    {
        byte[] exif =
        [
            0xFF, 0xE1, 0, 34, .. "Exif\0\0"u8,
            .. "MM"u8, 0, 42, 0, 0, 0, 8, // TIFF başlığı
            0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, (byte)orientation, 0, 0, 0, 0, 0, 0,
        ];
        return [.. jpeg[..2], .. exif, .. jpeg[2..]];
    }

    private static uint Crc32(ReadOnlySpan<byte> data)
    {
        var crc = 0xFFFFFFFF;
        foreach (var b in data)
        {
            crc ^= b;
            for (var i = 0; i < 8; i++)
            {
                crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
            }
        }
        return ~crc;
    }
}
