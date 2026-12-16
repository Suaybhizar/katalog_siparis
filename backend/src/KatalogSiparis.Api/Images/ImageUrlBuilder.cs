using KatalogSiparis.Application.Common.Interfaces;
using Microsoft.Extensions.Options;

namespace KatalogSiparis.Api.Images;

/// <summary>Dosya adından mutlak görsel adresi. Dosya klasörde yoksa adres yine üretilir; istemci 404'te yer tutucu gösterir.</summary>
public sealed class ImageUrlBuilder(IHttpContextAccessor accessor, IOptions<ImageOptions> options) : IImageUrlBuilder
{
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

        return $"{baseUrl}{ImageOptions.RequestPath}/{Uri.EscapeDataString(fileName)}";
    }
}
