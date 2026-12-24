using FluentValidation;
using FluentValidation.Results;
using Microsoft.AspNetCore.Mvc.Filters;

namespace KatalogSiparis.Api.Uploads;

/// <summary>
/// Formu model bağlamadan önce okur. Aksi halde boyut sınırı veya bozuk form hatası, çerçevenin İngilizce
/// mesajıyla ModelState'e yazılırdı. Okunan form istekte saklanır; bağlama yeniden okumaz.
/// Hata "file" alanında döner.
/// </summary>
[AttributeUsage(AttributeTargets.Method)]
public abstract class UploadFormAttribute(long maxFileBytes, string requiredMessage, string tooLargeMessage)
    : Attribute, IAsyncResourceFilter
{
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
                var tooLarge = request.ContentLength is null || request.ContentLength > maxFileBytes;
                throw new ValidationException([new ValidationFailure("file", tooLarge ? tooLargeMessage : requiredMessage)]);
            }
        }

        await next();
    }
}
