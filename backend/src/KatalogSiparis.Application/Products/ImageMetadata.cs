using System.Buffers.Binary;

namespace KatalogSiparis.Application.Products;

/// <summary>
/// Görselden konum, cihaz, tarih ve yazar bilgisini (EXIF, XMP, IPTC, yorum) yeniden sıkıştırmadan çıkarır: ürün
/// görselleri herkese açık sunulur (KVKK). JPEG'de yön ve renk profili kalır. Yapısı çözülemeyen (bozuk) dosya aynen döner.
/// </summary>
public static class ImageMetadata
{
    private const byte App0 = 0xE0, App1 = 0xE1, App2 = 0xE2, App14 = 0xEE, App15 = 0xEF, Comment = 0xFE;
    private const byte StartOfScan = 0xDA, EndOfImage = 0xD9;

    public static byte[] Strip(byte[] image)
    {
        ArgumentNullException.ThrowIfNull(image);
        var clean = ProductImageService.DetectFormat(image)?.Extension switch
        {
            ".jpg" => Jpeg(image),
            ".png" => Png(image),
            ".webp" => WebP(image),
            _ => null,
        };
        return clean ?? image;
    }

    private static byte[]? Jpeg(byte[] image)
    {
        using var output = new MemoryStream(image.Length);
        output.Write(image, 0, 2);
        var position = 2;
        while (position + 4 <= image.Length)
        {
            if (image[position] != 0xFF)
            {
                return null;
            }
            var marker = image[position + 1];
            if (marker == 0xFF)
            {
                position++; // dolgu baytı
                continue;
            }
            var end = position + 2 + BinaryPrimitives.ReadUInt16BigEndian(image.AsSpan(position + 2));
            if (end < position + 4 || end > image.Length)
            {
                return null;
            }

            var body = image.AsSpan(position + 4, end - position - 4);
            if (marker == App1 && body.StartsWith("Exif\0\0"u8))
            {
                if (Orientation(body[6..]) is > 1 and <= 8 and var orientation)
                {
                    output.Write(OrientationOnlyExif((byte)orientation));
                }
            }
            else if (IsNeeded(marker, body))
            {
                output.Write(image, position, end - position);
            }
            position = end;

            if (marker == StartOfScan)
            {
                var scanEnd = EndOfScan(image, position);
                output.Write(image, position, scanEnd - position);
                position = scanEnd;
            }
            if (position + 2 <= image.Length && image[position] == 0xFF && image[position + 1] == EndOfImage)
            {
                // Bitişten sonrası (ikinci fotoğraf, video) yazılmaz.
                output.Write([0xFF, EndOfImage]);
                return output.ToArray();
            }
        }
        // Sonu kesik dosya: okunabilen kısım temizlenmiş haliyle kalır.
        output.Write(image, position, image.Length - position);
        return output.ToArray();
    }

    /// <summary>Görüntülemeye gerekmeyen uygulama bölümleri ve yorumlar atılır.</summary>
    private static bool IsNeeded(byte marker, ReadOnlySpan<byte> body) => marker switch
    {
        App0 => body.StartsWith("JFIF\0"u8),
        App2 => body.StartsWith("ICC_PROFILE\0"u8),
        App14 => body.StartsWith("Adobe"u8),
        >= App1 and <= App15 or Comment => false,
        _ => true,
    };

    /// <summary>Sıkıştırılmış verinin bittiği yer: veri baytı (FF 00) ve RST olmayan ilk işaret.</summary>
    private static int EndOfScan(byte[] image, int position)
    {
        for (; position + 1 < image.Length; position++)
        {
            if (image[position] == 0xFF && image[position + 1] is not (0x00 or 0xFF or (>= 0xD0 and <= 0xD7)))
            {
                return position;
            }
        }
        return image.Length;
    }

    /// <summary>TIFF başlığındaki ilk dizinden yön (0x0112); yoksa veya bozuksa null.</summary>
    private static int? Orientation(ReadOnlySpan<byte> tiff)
    {
        if (tiff.Length < 8)
        {
            return null;
        }
        var little = tiff.StartsWith("II"u8);
        if (!little && !tiff.StartsWith("MM"u8))
        {
            return null;
        }
        var offset = little ? BinaryPrimitives.ReadUInt32LittleEndian(tiff[4..]) : BinaryPrimitives.ReadUInt32BigEndian(tiff[4..]);
        if (offset > tiff.Length - 2)
        {
            return null;
        }
        var directory = tiff[(int)offset..];
        var count = UInt16(directory, little);
        for (var i = 0; i < count && 2 + (i + 1) * 12 <= directory.Length; i++)
        {
            var entry = directory.Slice(2 + i * 12, 12);
            if (UInt16(entry, little) == 0x0112)
            {
                return UInt16(entry[8..], little);
            }
        }
        return null;
    }

    private static ushort UInt16(ReadOnlySpan<byte> data, bool little) =>
        little ? BinaryPrimitives.ReadUInt16LittleEndian(data) : BinaryPrimitives.ReadUInt16BigEndian(data);

    private static byte[] OrientationOnlyExif(byte orientation) =>
    [
        0xFF, App1, 0, 34, .. "Exif\0\0"u8,
        .. "MM"u8, 0, 42, 0, 0, 0, 8,
        0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, orientation, 0, 0, 0, 0, 0, 0,
    ];

    private static byte[]? Png(byte[] image)
    {
        using var output = new MemoryStream(image.Length);
        output.Write(image, 0, 8);
        var position = 8;
        while (position + 12 <= image.Length)
        {
            var length = BinaryPrimitives.ReadUInt32BigEndian(image.AsSpan(position));
            if (length > image.Length - position - 12)
            {
                return null;
            }
            var size = (int)length + 12;
            var type = image.AsSpan(position + 4, 4);
            if (!(type.SequenceEqual("eXIf"u8) || type.SequenceEqual("tEXt"u8) || type.SequenceEqual("zTXt"u8)
                || type.SequenceEqual("iTXt"u8) || type.SequenceEqual("tIME"u8)))
            {
                output.Write(image, position, size);
            }
            if (type.SequenceEqual("IEND"u8))
            {
                return output.ToArray();
            }
            position += size;
        }
        return null;
    }

    private static byte[]? WebP(byte[] image)
    {
        const byte metadataFlags = 0x0C; // VP8X: EXIF (0x08) ve XMP (0x04) var
        var end = 8L + BinaryPrimitives.ReadUInt32LittleEndian(image.AsSpan(4));
        if (end > image.Length)
        {
            return null;
        }
        using var output = new MemoryStream(image.Length);
        output.Write(image, 0, 12);
        var position = 12;
        while (position < end)
        {
            if (position + 8 > end)
            {
                return null;
            }
            var length = BinaryPrimitives.ReadUInt32LittleEndian(image.AsSpan(position + 4));
            var next = position + 8L + length + length % 2;
            if (next > end)
            {
                return null;
            }
            var type = image.AsSpan(position, 4);
            if (!type.SequenceEqual("EXIF"u8) && !type.SequenceEqual("XMP "u8))
            {
                var chunk = image.AsSpan(position, (int)(next - position)).ToArray();
                if (type.SequenceEqual("VP8X"u8) && length > 0)
                {
                    chunk[8] = (byte)(chunk[8] & ~metadataFlags);
                }
                output.Write(chunk);
            }
            position = (int)next;
        }
        var clean = output.ToArray();
        BinaryPrimitives.WriteInt32LittleEndian(clean.AsSpan(4), clean.Length - 8);
        return clean;
    }
}
