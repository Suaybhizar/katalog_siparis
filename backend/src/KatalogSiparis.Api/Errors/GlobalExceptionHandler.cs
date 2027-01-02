using System.Globalization;
using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.AspNetCore.Diagnostics;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Errors;

/// <summary>
/// Hataları ProblemDetails'e çevirir:
/// doğrulama → 400 (alan bazında), kimlik doğrulanamadı → 401, yetki yok → 403, bulunamadı → 404,
/// çakışma ve benzersiz indeks ihlali → 409, diğer her şey → 500.
/// Beklenmeyen hatanın mesajı ve stack trace istemciye hiçbir ortamda gönderilmez; ayrıntı logdadır.
/// Loga istisnanın kendisi değil <see cref="SafeExceptionText"/> yazılır: SQL Server mesajı kişisel veri taşıyabilir.
/// </summary>
public sealed class GlobalExceptionHandler(
    IProblemDetailsService problemDetailsService,
    ILogger<GlobalExceptionHandler> logger) : IExceptionHandler
{
    public const string TooLargeTitle = "Gönderilen veri çok büyük.";
    public const string BadRequestTitle = "İstek okunamadı.";
    public const string DuplicateTitle = "Bu kayıt zaten var.";

    public async ValueTask<bool> TryHandleAsync(
        HttpContext httpContext, Exception exception, CancellationToken cancellationToken)
    {
        ProblemDetails problem;
        switch (exception)
        {
            case ValidationException validation:
                logger.LogWarning("Doğrulama hatası: {Method} {Path}", httpContext.Request.Method, httpContext.Request.Path);
                problem = new HttpValidationProblemDetails(validation.Errors
                    .GroupBy(e => e.PropertyName)
                    .ToDictionary(g => g.Key, g => g.Select(e => e.ErrorMessage).Distinct().ToArray()))
                {
                    Status = StatusCodes.Status400BadRequest,
                    Title = "Gönderilen bilgiler geçersiz.",
                };
                break;

            case AuthenticationFailedException failed:
                // E-posta loglanmaz (kişisel veri); kullanıcı kimliği varsa denetim kaydındadır.
                logger.LogWarning("Kimlik doğrulanamadı: {Method} {Path}", httpContext.Request.Method, httpContext.Request.Path);
                problem = new ProblemDetails { Status = StatusCodes.Status401Unauthorized, Title = failed.Message };
                break;

            case NotFoundException notFound:
                problem = new ProblemDetails { Status = StatusCodes.Status404NotFound, Title = notFound.Message };
                break;

            case ForbiddenException forbidden:
                logger.LogWarning("Yetkisiz erişim denemesi: {Method} {Path}", httpContext.Request.Method, httpContext.Request.Path);
                problem = new ProblemDetails { Status = StatusCodes.Status403Forbidden, Title = forbidden.Message };
                break;

            case ConflictException conflict:
                logger.LogWarning("Çakışma: {Method} {Path}: {Message}", httpContext.Request.Method, httpContext.Request.Path, conflict.Message);
                problem = new ProblemDetails { Status = StatusCodes.Status409Conflict, Title = conflict.Message };
                break;

            case PriceChangedException changed:
                problem = new ProblemDetails { Status = StatusCodes.Status409Conflict, Title = changed.Message };
                problem.Extensions["code"] = PriceChangedException.Code;
                // Para metin olarak gider (D-030).
                problem.Extensions["currentGrandTotal"] = changed.CurrentGrandTotal.ToString("0.00", CultureInfo.InvariantCulture);
                break;

            case BadHttpRequestException bad:
                // Kestrel'in reddettiği istek (ör. 413 çok büyük gövde) sunucu hatası değildir.
                logger.LogWarning("Bozuk istek: {Method} {Path} {Status}", httpContext.Request.Method, httpContext.Request.Path, bad.StatusCode);
                problem = new ProblemDetails
                {
                    Status = bad.StatusCode,
                    Title = bad.StatusCode == StatusCodes.Status413PayloadTooLarge ? TooLargeTitle : BadRequestTitle,
                };
                break;

            case UniqueConstraintException:
                // Servis dışından gelen indeks ihlali: hangi indeks olduğu istemciye söylenmez.
                logger.LogWarning("Benzersiz indeks ihlali: {Method} {Path} {Error}", httpContext.Request.Method, httpContext.Request.Path, SafeExceptionText.Describe(exception));
                problem = new ProblemDetails { Status = StatusCodes.Status409Conflict, Title = DuplicateTitle };
                break;

            default:
                logger.LogError("Beklenmeyen hata: {Method} {Path} {Error}", httpContext.Request.Method, httpContext.Request.Path, SafeExceptionText.Describe(exception));
                problem = new ProblemDetails
                {
                    Status = StatusCodes.Status500InternalServerError,
                    Title = "Beklenmeyen bir hata oluştu.",
                };
                break;
        }

        httpContext.Response.StatusCode = problem.Status!.Value;
        return await problemDetailsService.TryWriteAsync(new ProblemDetailsContext
        {
            HttpContext = httpContext,
            Exception = exception,
            ProblemDetails = problem,
        });
    }
}
