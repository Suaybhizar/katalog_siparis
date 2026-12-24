using System.Globalization;
using FluentValidation;
using FluentValidation.Results;
using KatalogSiparis.Api.Auth;
using KatalogSiparis.Api.Uploads;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.DataImport;
using KatalogSiparis.Domain.Enums;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Controllers;

/// <summary>Excel ile toplu ürün ve fiyat aktarımı (yalnızca admin): .xlsx, en fazla 5 MB.</summary>
[Authorize(Policy = Policies.AdminOnly)]
[Route("api/v1/imports")]
public sealed class ImportsController(ImportService imports, ImportQueryService query) : ApiControllerBase
{
    private const string PriceListRequiredMessage = "Fiyat listesi seçilmelidir.";

    /// <summary>
    /// Ürün ekler veya günceller. Hatalı satır olsa da 200: sonuç yanıtta, hatalı satırlar errors.xlsx'te.
    /// Başka bir aktarım çalışıyorsa 409.
    /// </summary>
    [HttpPost("products")]
    [RequestSizeLimit(ExcelUploadFormAttribute.MaxRequestBytes)]
    [RequestFormLimits(MultipartBodyLengthLimit = ExcelUploadFormAttribute.MaxRequestBytes)]
    [ExcelUploadForm]
    [ProducesResponseType<ImportJobDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public async Task<ImportJobDto> ImportProducts(IFormFile? file, CancellationToken cancellationToken)
    {
        await using var content = file?.OpenReadStream();
        var id = await imports.ImportProductsAsync(ToUpload(file, content), cancellationToken);
        return await query.GetAsync(id, cancellationToken);
    }

    /// <summary>Seçilen fiyat listesine fiyat yazar; dosyada olmayan kalemlere dokunmaz. Başka bir aktarım çalışıyorsa 409.</summary>
    [HttpPost("prices")]
    [RequestSizeLimit(ExcelUploadFormAttribute.MaxRequestBytes)]
    [RequestFormLimits(MultipartBodyLengthLimit = ExcelUploadFormAttribute.MaxRequestBytes)]
    [ExcelUploadForm]
    [ProducesResponseType<ImportJobDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public async Task<ImportJobDto> ImportPrices(
        IFormFile? file, [FromForm] string? priceListId, CancellationToken cancellationToken)
    {
        // Metin olarak alınır: sayı olmayan değerde de çerçevenin İngilizce mesajı yerine bu mesaj dönsün.
        if (!int.TryParse(priceListId, NumberStyles.None, CultureInfo.InvariantCulture, out var listId) || listId <= 0)
        {
            throw new ValidationException([new ValidationFailure(nameof(priceListId), PriceListRequiredMessage)]);
        }

        await using var content = file?.OpenReadStream();
        var id = await imports.ImportPricesAsync(listId, ToUpload(file, content), cancellationToken);
        return await query.GetAsync(id, cancellationToken);
    }

    /// <summary>Aktarım geçmişi, en yeni önce.</summary>
    [HttpGet]
    [ProducesResponseType<PagedResult<ImportJobListItemDto>>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    public Task<PagedResult<ImportJobListItemDto>> List(
        [FromQuery] int page = 1, [FromQuery] int pageSize = Paging.DefaultPageSize,
        CancellationToken cancellationToken = default) =>
        query.ListAsync(page, pageSize, cancellationToken);

    /// <summary>Aktarım ayrıntısı; hatalı satırların ilk 100'ü.</summary>
    [HttpGet("{id:int}")]
    [ProducesResponseType<ImportJobDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public Task<ImportJobDto> Get(int id, CancellationToken cancellationToken) =>
        query.GetAsync(id, cancellationToken);

    /// <summary>Hatalı satırların tamamı; düzeltilip aynı dosya yeniden yüklenebilir.</summary>
    [HttpGet("{id:int}/errors.xlsx")]
    [ProducesResponseType<FileContentResult>(StatusCodes.Status200OK, ExcelUpload.ExcelContentType)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Errors(int id, CancellationToken cancellationToken) =>
        File(await query.ErrorWorkbookAsync(id, cancellationToken), ExcelUpload.ExcelContentType, $"aktarim-{id}-hatalar.xlsx");

    /// <summary>Boş şablon; type: products veya prices.</summary>
    [HttpGet("templates/{type}")]
    [ProducesResponseType<FileContentResult>(StatusCodes.Status200OK, ExcelUpload.ExcelContentType)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> Template(string type, CancellationToken cancellationToken)
    {
        (ImportJobType Type, string FileName)? template = type switch
        {
            "products" => (ImportJobType.Product, "urun-sablonu.xlsx"),
            "prices" => (ImportJobType.Price, "fiyat-sablonu.xlsx"),
            _ => null,
        };
        return template is { } found
            ? File(await query.TemplateAsync(found.Type, cancellationToken), ExcelUpload.ExcelContentType, found.FileName)
            : NotFound();
    }

    private static ExcelUpload? ToUpload(IFormFile? file, Stream? content) =>
        file is null || content is null ? null : new ExcelUpload(content, file.Length, file.FileName, file.ContentType);
}
