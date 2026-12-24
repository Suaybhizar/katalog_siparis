using System.Globalization;
using KatalogSiparis.Application.Common.Interfaces;
using Microsoft.Extensions.Options;

namespace KatalogSiparis.Api.Images;

/// <summary>
/// Dosya adından mutlak görsel adresi. Dosya varsa değişme zamanı ?v ile eklenir: yanıt bir gün önbellekte kaldığı için
/// aynı adlı yeni görsel ancak yeni adresle görünür (D-041). Dosya yoksa adres parametresiz üretilir; istemci 404'te yer tutucu gösterir.
/// </summary>
public sealed class ImageUrlBuilder(
    IHttpContextAccessor accessor, IOptions<ImageOptions> options, IHostEnvironment environment) : IImageUrlBuilder
{
    private readonly string _root = options.Value.GetRootDirectory(environment.ContentRootPath);

    public string? ProductImage(string? fileName)
    {
        if (string.IsNullOrWhiteSpace(fileName) || BaseUrl() is not { } baseUrl)
        {
            return null;
        }

        var file = new FileInfo(Path.Combine(_root, fileName));
        return $"{baseUrl}/{Uri.EscapeDataString(fileName)}{(file.Exists ? Version(file) : "")}";
    }

    public string? ProductThumbnail(string? fileName)
    {
        if (string.IsNullOrWhiteSpace(fileName) || BaseUrl() is not { } baseUrl)
        {
            return null;
        }

        var name = ImageOptions.ThumbnailFileName(fileName);
        var image = new FileInfo(Path.Combine(_root, fileName));
        var thumbnail = new FileInfo(Path.Combine(_root, ImageOptions.ThumbnailFolder, name));
        // Zamanı büyük görselden farklıysa kopya eski görsele aittir (ör. yenisi yazılamadı): gösterilmez.
        return image.Exists && thumbnail.Exists && thumbnail.LastWriteTimeUtc == image.LastWriteTimeUtc
            ? $"{baseUrl}/{ImageOptions.ThumbnailFolder}/{Uri.EscapeDataString(name)}{Version(image)}"
            : null;
    }

    private static string Version(FileInfo file) =>
        string.Create(CultureInfo.InvariantCulture, $"?v={file.LastWriteTimeUtc.Ticks}");

    private string? BaseUrl()
    {
        var baseUrl = options.Value.PublicBaseUrl?.TrimEnd('/');
        if (string.IsNullOrEmpty(baseUrl))
        {
            var request = accessor.HttpContext?.Request;
            if (request is null)
            {
                return null;
            }

            baseUrl = $"{request.Scheme}://{request.Host.ToUriComponent()}{request.PathBase.ToUriComponent()}";
        }
        return baseUrl + ImageOptions.RequestPath;
    }
}
