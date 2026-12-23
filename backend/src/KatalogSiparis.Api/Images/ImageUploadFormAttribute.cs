using KatalogSiparis.Application.Products;
using Microsoft.AspNetCore.Mvc.Filters;

namespace KatalogSiparis.Api.Images;

/// <summary>
/// Formu model bağlamadan önce okur. Aksi halde boyut sınırı veya bozuk form hatası, çerçevenin İngilizce
/// mesajıyla ModelState'e yazılırdı. Okunan form istekte saklanır; bağlama yeniden okumaz.
/// </summary>
[AttributeUsage(AttributeTargets.Method)]
public sealed class ImageUploadFormAttribute : Attribute, IAsyncResourceFilter
{
    /// <summary>Dosya sınırı + multipart başlıkları için pay.</summary>
    public const int MaxRequestBytes = 3 * 1024 * 1024;

    public async Task OnResourceExecutionAsync(ResourceExecutingContext context, ResourceExecutionDelegate next)
    {
        var request = context.HttpContext.Request;
        if (request.HasFormContentType)
        {
            try
            {
                await request.ReadFormAsync(context.HttpContext.RequestAborted);
            }
            catch (Exception ex) when (ex is InvalidDataException or IOException)
            {
                // Uzunluğu bildirilmeyen (chunked) istekte sınır aşımı bozuk formdan ayrılamaz; olası neden boyuttur.
                var tooLarge = request.ContentLength is null or > ProductImageService.MaxFileBytes;
                throw ProductImageService.InvalidFile(
                    tooLarge ? ProductImageService.TooLargeMessage : ProductImageService.RequiredMessage);
            }
        }

        await next();
    }
}
