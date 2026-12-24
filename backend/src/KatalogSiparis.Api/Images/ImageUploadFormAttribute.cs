using KatalogSiparis.Api.Uploads;
using KatalogSiparis.Application.Products;

namespace KatalogSiparis.Api.Images;

/// <summary>Ürün görseli yükleme formu (<see cref="UploadFormAttribute"/>).</summary>
public sealed class ImageUploadFormAttribute()
    : UploadFormAttribute(ProductImageService.MaxFileBytes, ProductImageService.RequiredMessage, ProductImageService.TooLargeMessage)
{
    /// <summary>Dosya sınırı + multipart başlıkları için pay.</summary>
    public const int MaxRequestBytes = 3 * 1024 * 1024;
}
