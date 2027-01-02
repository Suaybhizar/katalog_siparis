using System.Buffers.Binary;
using System.Text;
using KatalogSiparis.Application.Products;
using SkiaSharp;

namespace KatalogSiparis.UnitTests.Images;

/// <summary>Yayınlanan görselde konum, cihaz ve yazar bilgisi kalmamalı; piksel ve yön değişmemeli.</summary>
public class ImageMetadataTests
{
    private const string Secret = "GPS-41.0082-28.9784";

    private static readonly byte[] SecretBytes = Encoding.ASCII.GetBytes(Secret);

    private static byte[] Encode(SKEncodedImageFormat format)
    {
        using var bitmap = new SKBitmap(40, 20);
        bitmap.Erase(SKColors.Teal);
        using var data = bitmap.Encode(format, 90);
        return data.ToArray();
    }

    private static byte[] Segment(byte marker, byte[] body)
    {
        var length = new byte[2];
        BinaryPrimitives.WriteUInt16BigEndian(length, (ushort)(body.Length + 2));
        return [0xFF, marker, .. length, .. body];
    }

    /// <summary>Yön + gizli metin taşıyan Exif bölümü.</summary>
    private static byte[] Exif(byte orientation, bool littleEndian = false) => Segment(0xE1,
    [
        .. "Exif\0\0"u8,
        .. littleEndian
            ? (byte[])[.. "II"u8, 42, 0, 8, 0, 0, 0, 1, 0, 0x12, 0x01, 3, 0, 1, 0, 0, 0, orientation, 0, 0, 0, 0, 0, 0, 0]
            : [.. "MM"u8, 0, 42, 0, 0, 0, 8, 0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, orientation, 0, 0, 0, 0, 0, 0],
        .. SecretBytes,
    ]);

    private static byte[] Chunk(string type, byte[] body, bool bigEndian)
    {
        var length = new byte[4];
        if (bigEndian)
        {
            BinaryPrimitives.WriteInt32BigEndian(length, body.Length);
            return [.. length, .. Encoding.ASCII.GetBytes(type), .. body, 0, 0, 0, 0];
        }
        BinaryPrimitives.WriteInt32LittleEndian(length, body.Length);
        return [.. Encoding.ASCII.GetBytes(type), .. length, .. body, .. new byte[body.Length % 2]];
    }

    private static bool Leaks(byte[] image) => image.AsSpan().IndexOf(SecretBytes) >= 0;

    private static SKColor[] Pixels(byte[] image)
    {
        using var bitmap = SKBitmap.Decode(image);
        return bitmap.Pixels;
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void Jpeg_loses_metadata_but_keeps_pixels_and_orientation(bool littleEndian)
    {
        var jpeg = Encode(SKEncodedImageFormat.Jpeg);
        byte[] original =
        [
            .. jpeg[..2], .. Exif(6, littleEndian), .. Segment(0xE1, [.. "http://ns.adobe.com/xap/1.0/\0"u8, .. SecretBytes]),
            .. Segment(0xE2, [.. "MPF\0"u8, .. SecretBytes]), .. Segment(0xED, SecretBytes), .. Segment(0xFE, SecretBytes),
            .. jpeg[2..], .. SecretBytes, // bitişten sonra eklenen veri (ör. hareketli fotoğraf)
        ];

        var clean = ImageMetadata.Strip(original);

        Leaks(original).Should().BeTrue();
        Leaks(clean).Should().BeFalse();
        Pixels(clean).Should().Equal(Pixels(original));
        using var data = SKData.CreateCopy(clean);
        using var codec = SKCodec.Create(data);
        codec.EncodedOrigin.Should().Be(SKEncodedOrigin.RightTop);
    }

    [Fact]
    public void Jpeg_keeps_color_profile()
    {
        var jpeg = Encode(SKEncodedImageFormat.Jpeg);
        var profile = Segment(0xE2, [.. "ICC_PROFILE\0"u8, 1, 1, 9, 8, 7]);

        ImageMetadata.Strip([.. jpeg[..2], .. profile, .. jpeg[2..]]).AsSpan().IndexOf(profile).Should().BePositive();
    }

    [Fact]
    public void Png_loses_text_and_exif_chunks()
    {
        var png = Encode(SKEncodedImageFormat.Png);
        const int afterHeader = 8 + 25; // imza + IHDR
        byte[] original =
        [
            .. png[..afterHeader], .. Chunk("eXIf", SecretBytes, true), .. Chunk("tEXt", SecretBytes, true),
            .. Chunk("iTXt", SecretBytes, true), .. Chunk("zTXt", SecretBytes, true), .. Chunk("tIME", SecretBytes, true),
            .. png[afterHeader..], .. SecretBytes,
        ];

        ImageMetadata.Strip(original).Should().Equal(png);
    }

    [Fact]
    public void Webp_loses_exif_and_xmp_chunks_and_their_flags()
    {
        var webp = Encode(SKEncodedImageFormat.Webp);
        byte[] header = [0x0C, 0, 0, 0, 39, 0, 0, 19, 0, 0]; // EXIF + XMP bayrağı, 40x20
        byte[] body =
        [
            .. "WEBP"u8, .. Chunk("VP8X", header, false), .. webp[12..],
            .. Chunk("EXIF", SecretBytes, false), .. Chunk("XMP ", SecretBytes, false),
        ];
        var size = new byte[4];
        BinaryPrimitives.WriteInt32LittleEndian(size, body.Length);
        byte[] original = [.. "RIFF"u8, .. size, .. body];

        var clean = ImageMetadata.Strip(original);

        Leaks(clean).Should().BeFalse();
        clean[20].Should().Be(0);
        BinaryPrimitives.ReadInt32LittleEndian(clean.AsSpan(4)).Should().Be(clean.Length - 8);
        Pixels(clean).Should().Equal(Pixels(original));
    }

    [Fact]
    public void Clean_images_are_unchanged()
    {
        foreach (var format in new[] { SKEncodedImageFormat.Png, SKEncodedImageFormat.Webp })
        {
            var image = Encode(format);
            ImageMetadata.Strip(image).Should().Equal(image);
        }
    }

    [Fact]
    public void Broken_files_never_throw()
    {
        foreach (var format in new[] { SKEncodedImageFormat.Jpeg, SKEncodedImageFormat.Png, SKEncodedImageFormat.Webp })
        {
            var image = Encode(format);
            for (var length = 0; length < image.Length; length++)
            {
                var cut = image[..length];
                ((Action)(() => ImageMetadata.Strip(cut))).Should().NotThrow();
            }
        }
    }
}
