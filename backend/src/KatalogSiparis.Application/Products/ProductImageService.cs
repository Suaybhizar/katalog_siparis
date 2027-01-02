using System.Globalization;
using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Products;

/// <summary>Yüklenen dosya. İstemcinin dosya adı bilerek taşınmaz; yalnızca uzantısı doğrulamada kullanılır.</summary>
public sealed record ProductImageUpload(Stream Content, long Length, string Extension, string? ContentType);

public sealed record ProductImageDto(string? ImageUrl, string? ThumbnailUrl);

/// <summary>Kabul edilen görsel türü. <paramref name="Extension"/> diske yazılan uzantıdır.</summary>
public sealed record ProductImageFormat(string Extension, string ContentType);

/// <summary>
/// Ürün görseli yükleme (D-041). Tür dosyanın ilk baytlarından belirlenir; uzantı ve Content-Type aynı türü
/// göstermiyorsa 400. Dosya adı veritabanındaki barkod + algılanan türün uzantısıdır.
/// </summary>
public sealed class ProductImageService(
    IAppDbContext db,
    IProductImageStore store,
    IImageUrlBuilder images,
    IThumbnailGenerator thumbnails,
    ICurrentUser currentUser)
{
    /// <summary>2 MB; tam sınır geçerlidir.</summary>
    public const long MaxFileBytes = 2 * 1024 * 1024;

    public const string UploadedAction = "Görsel yüklendi";
    public const string RequiredMessage = "Görsel seçilmelidir.";
    public const string TooLargeMessage = "Görsel en fazla 2 MB olabilir.";
    public const string UnsupportedMessage = "Yalnızca JPG, PNG veya WebP görsel yüklenebilir.";
    public const string NotFoundMessage = "Ürün bulunamadı.";
    public const string InvalidBarcodeMessage = "Barkod yalnızca rakamlardan oluşmalıdır.";

    private const int SignatureLength = 12;

    private static readonly ProductImageFormat Jpeg = new(".jpg", "image/jpeg");
    private static readonly ProductImageFormat Png = new(".png", "image/png");
    private static readonly ProductImageFormat WebP = new(".webp", "image/webp");

    // Commit'ten sonraki eski dosya temizliği, araya giren başka bir yüklemenin yeni dosyasını silmesin.
    // Görseller yerel diskte olduğundan süreç içi kilit yeterli.
    private static readonly SemaphoreSlim PublishLock = new(1, 1);

    public async Task<ProductImageDto> UploadAsync(
        string barcode, ProductImageUpload? upload, CancellationToken cancellationToken = default)
    {
        var format = await ValidateAsync(upload, cancellationToken);

        var target = await db.Products.AsNoTracking()
            .Where(p => p.Barcode == barcode)
            .Select(p => new { p.Id, p.Barcode })
            .SingleOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);
        if (target.Barcode.Length == 0 || !target.Barcode.All(char.IsAsciiDigit))
        {
            throw RegistrationSupport.Invalid("barcode", InvalidBarcodeMessage);
        }

        var fileName = target.Barcode + format.Extension;
        var content = ImageMetadata.Strip(await ReadAsync(upload!.Content, cancellationToken));
        // Üretilemezse null: yükleme yine başarılıdır, listede büyük görsel kullanılır.
        var thumbnail = thumbnails.Create(content);
        using var clean = new MemoryStream(content, writable: false);
        var temporaryName = await store.SaveTemporaryAsync(clean, cancellationToken);
        try
        {
            await PublishLock.WaitAsync(cancellationToken);
            try
            {
                await PublishAsync(target.Id, temporaryName, fileName);
                await store.DeleteOtherFormatsAsync(fileName);
                await store.ReplaceThumbnailAsync(fileName, thumbnail);
            }
            finally
            {
                PublishLock.Release();
            }
        }
        finally
        {
            await store.DeleteTemporaryAsync(temporaryName);
        }

        return new ProductImageDto(images.ProductImage(fileName), images.ProductThumbnail(fileName));
    }

    private static async Task<byte[]> ReadAsync(Stream content, CancellationToken cancellationToken)
    {
        using var copy = new MemoryStream();
        await content.CopyToAsync(copy, cancellationToken);
        return copy.ToArray();
    }

    /// <summary>Dosyayı doğrular ve algılanan türü döner; akışı başa sarar.</summary>
    public static async Task<ProductImageFormat> ValidateAsync(
        ProductImageUpload? upload, CancellationToken cancellationToken = default)
    {
        if (upload is null || upload.Length == 0)
        {
            throw InvalidFile(RequiredMessage);
        }
        if (upload.Length > MaxFileBytes)
        {
            throw InvalidFile(TooLargeMessage);
        }

        var header = new byte[SignatureLength];
        var read = await upload.Content.ReadAtLeastAsync(header, SignatureLength, throwOnEndOfStream: false, cancellationToken);
        upload.Content.Position = 0;

        var format = DetectFormat(header.AsSpan(0, read));
        if (format is null || FormatOfExtension(upload.Extension) != format || MediaType(upload.ContentType) != format.ContentType)
        {
            throw InvalidFile(UnsupportedMessage);
        }
        return format;
    }

    /// <summary>Türü dosyanın ilk baytlarından belirler; tanınmıyorsa null.</summary>
    public static ProductImageFormat? DetectFormat(ReadOnlySpan<byte> header)
    {
        if (header.StartsWith((ReadOnlySpan<byte>)[0xFF, 0xD8, 0xFF]))
        {
            return Jpeg;
        }
        if (header.StartsWith((ReadOnlySpan<byte>)[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]))
        {
            return Png;
        }
        return header.Length >= SignatureLength && header.StartsWith("RIFF"u8) && header[8..].StartsWith("WEBP"u8) ? WebP : null;
    }

    public static ValidationException InvalidFile(string message) => RegistrationSupport.Invalid("file", message);

    private static ProductImageFormat? FormatOfExtension(string extension) => extension.ToLowerInvariant() switch
    {
        ".jpg" or ".jpeg" => Jpeg,
        ".png" => Png,
        ".webp" => WebP,
        _ => null,
    };

    // "image/png; charset=..." gibi parametreler türü değiştirmez.
    private static string? MediaType(string? contentType) => contentType?.Split(';')[0].Trim().ToLowerInvariant();

    /// <summary>
    /// Kayıt, denetim ve dosya taşıma tek işlemde. İstemci kopsa da yarıda kesilmesin diye iptal belirteci verilmez:
    /// taşımadan sonra iptal, dosya ile veritabanını ayırırdı.
    /// </summary>
    private async Task PublishAsync(int productId, string temporaryName, string fileName)
    {
        Product? product = null;
        AuditLog? audit = null;
        var published = false;

        await db.ExecuteInTransactionAsync(async () =>
        {
            // Geçici hatada baştan çalışır: geri alınan denemenin izlenen kayıtları bırakılır, taşınmış dosya yeniden taşınmaz.
            if (product is not null)
            {
                db.Entry(product).State = EntityState.Detached;
            }
            if (audit is not null)
            {
                db.Entry(audit).State = EntityState.Detached;
            }

            product = await db.Products.SingleOrDefaultAsync(p => p.Id == productId)
                ?? throw new NotFoundException(NotFoundMessage);
            audit = new AuditLog
            {
                UserId = currentUser.UserId,
                Action = UploadedAction,
                Entity = nameof(Product),
                EntityId = productId.ToString(CultureInfo.InvariantCulture),
                OldValues = RegistrationSupport.ToAuditJson(new { product.ImageFileName }),
                NewValues = RegistrationSupport.ToAuditJson(new { ImageFileName = fileName }),
                Ip = currentUser.IpAddress,
            };
            db.AuditLogs.Add(audit);

            product.ImageFileName = fileName;
            // Ad aynı kalsa da ürün güncellensin: RowVersion denetlenir, UpdatedAt yeni görseli gösterir.
            db.Entry(product).Property(p => p.ImageFileName).IsModified = true;
            await RegistrationSupport.SaveAsync(db, RegistrationSupport.ConcurrencyMessage, CancellationToken.None, product, audit);

            if (!published)
            {
                await store.PublishAsync(temporaryName, fileName);
                published = true;
            }
        }, CancellationToken.None);
    }
}
