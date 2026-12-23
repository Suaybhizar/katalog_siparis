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
        if (string.IsNullOrWhiteSpace(fileName))
        {
            return null;
        }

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

        var file = new FileInfo(Path.Combine(_root, fileName));
        var version = file.Exists ? string.Create(CultureInfo.InvariantCulture, $"?v={file.LastWriteTimeUtc.Ticks}") : "";
        return $"{baseUrl}{ImageOptions.RequestPath}/{Uri.EscapeDataString(fileName)}{version}";
    }
}
