using KatalogSiparis.Application.Common.Interfaces;
using Microsoft.Extensions.Logging;
using SkiaSharp;

namespace KatalogSiparis.Infrastructure.Images;

/// <summary>SkiaSharp ile küçük görsel (D-048): en uzun kenar en fazla 320 px, WebP, oran ve yön korunur, büyütme yok.</summary>
internal sealed class SkiaThumbnailGenerator(ILogger<SkiaThumbnailGenerator> logger) : IThumbnailGenerator
{
    public const int MaxSide = 320;

    /// <summary>
    /// Küçük bir dosya çok büyük bir görsele açılabilir. Boyut, pikseller çözülmeden başlıktan okunur; 40 MP üstü çözülmez.
    /// </summary>
    public const long MaxPixels = 40_000_000;

    private const int Quality = 80;

    public byte[]? Create(byte[] image)
    {
        ArgumentNullException.ThrowIfNull(image);
        try
        {
            return CreateCore(image);
        }
        catch (Exception ex) when (ex is not OutOfMemoryException)
        {
            // Yerel kitaplık yüklenemese de görsel yükleme çalışmaya devam etsin.
            logger.LogWarning(ex, "Küçük görsel üretilemedi");
            return null;
        }
    }

    private byte[]? CreateCore(byte[] image)
    {
        using var data = SKData.CreateCopy(image);
        using var codec = SKCodec.Create(data);
        if (codec is null)
        {
            logger.LogWarning("Küçük görsel üretilemedi: görsel çözülemiyor");
            return null;
        }

        var size = codec.Info.Size;
        if (size.Width <= 0 || size.Height <= 0 || (long)size.Width * size.Height > MaxPixels)
        {
            logger.LogWarning("Küçük görsel üretilemedi: boyut {Width}x{Height}", size.Width, size.Height);
            return null;
        }

        var scale = Math.Min(1f, (float)MaxSide / Math.Max(size.Width, size.Height));
        // JPEG ve WebP küçültülerek çözülebilir: bellek ve süre kazancı. Desteklenmiyorsa tam boyut döner.
        var decodeSize = codec.GetScaledDimensions(scale);
        using var bitmap = new SKBitmap(new SKImageInfo(decodeSize.Width, decodeSize.Height, SKColorType.Rgba8888, SKAlphaType.Premul));
        if (codec.GetPixels(bitmap.Info, bitmap.GetPixels()) != SKCodecResult.Success)
        {
            logger.LogWarning("Küçük görsel üretilemedi: görsel eksik veya bozuk");
            return null;
        }

        var width = Math.Max(1, (int)Math.Round(size.Width * scale));
        var height = Math.Max(1, (int)Math.Round(size.Height * scale));
        var swapsAxes = codec.EncodedOrigin >= SKEncodedOrigin.LeftTop;
        using var surface = SKSurface.Create(new SKImageInfo(
            swapsAxes ? height : width, swapsAxes ? width : height, SKColorType.Rgba8888, SKAlphaType.Premul));
        surface.Canvas.Clear(SKColors.Transparent);
        // Telefon fotoğrafında yön EXIF'tedir; küçük kopyada EXIF olmadığı için piksellere uygulanır.
        surface.Canvas.SetMatrix(OrientationMatrix(codec.EncodedOrigin, width, height));
        using var source = SKImage.FromBitmap(bitmap);
        surface.Canvas.DrawImage(
            source, new SKRect(0, 0, width, height), new SKSamplingOptions(SKFilterMode.Linear, SKMipmapMode.Linear));

        using var result = surface.Snapshot();
        using var encoded = result.Encode(SKEncodedImageFormat.Webp, Quality);
        return encoded?.ToArray();
    }

    /// <summary>EXIF yönünü düzelten dönüşüm; <paramref name="w"/> ve <paramref name="h"/> döndürülmeden önceki boyut.</summary>
    private static SKMatrix OrientationMatrix(SKEncodedOrigin origin, float w, float h) => origin switch
    {
        SKEncodedOrigin.TopRight => new SKMatrix(-1, 0, w, 0, 1, 0, 0, 0, 1),
        SKEncodedOrigin.BottomRight => new SKMatrix(-1, 0, w, 0, -1, h, 0, 0, 1),
        SKEncodedOrigin.BottomLeft => new SKMatrix(1, 0, 0, 0, -1, h, 0, 0, 1),
        SKEncodedOrigin.LeftTop => new SKMatrix(0, 1, 0, 1, 0, 0, 0, 0, 1),
        SKEncodedOrigin.RightTop => new SKMatrix(0, -1, h, 1, 0, 0, 0, 0, 1),
        SKEncodedOrigin.RightBottom => new SKMatrix(0, -1, h, -1, 0, w, 0, 0, 1),
        SKEncodedOrigin.LeftBottom => new SKMatrix(0, 1, 0, -1, 0, w, 0, 0, 1),
        _ => SKMatrix.Identity,
    };
}
