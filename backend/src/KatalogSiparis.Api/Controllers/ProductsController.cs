using KatalogSiparis.Api.Auth;
using KatalogSiparis.Api.Images;
using KatalogSiparis.Application.Catalog;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Products;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Controllers;

/// <summary>Katalog. Tüm roller okuyabilir; fiyat isteği yapanın rolüne ve müşterisine göre sunucuda çözülür.</summary>
public sealed class ProductsController(CatalogQueryService catalog, ProductImageService productImages) : ApiControllerBase
{
    /// <summary>Sayfalı ürün listesi: arama, marka, kategori (alt kategoriler dahil), sıralama, müşteriye göre fiyat.</summary>
    [HttpGet]
    [ProducesResponseType<PagedResult<ProductDto>>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public Task<PagedResult<ProductDto>> List([FromQuery] ProductListQuery query, CancellationToken cancellationToken) =>
        catalog.ListAsync(query, cancellationToken);

    [HttpGet("{barcode}")]
    [ProducesResponseType<ProductDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public Task<ProductDto> Get(string barcode, [FromQuery] int? customerId, CancellationToken cancellationToken) =>
        catalog.GetByBarcodeAsync(barcode, customerId, cancellationToken);

    /// <summary>Ürün görselini yükler veya değiştirir: JPG, PNG, WebP; en fazla 2 MB (D-041). Pasif ürüne de yüklenebilir.</summary>
    [HttpPut("{barcode}/image")]
    [Authorize(Policy = Policies.AdminOnly)]
    [RequestSizeLimit(ImageUploadFormAttribute.MaxRequestBytes)]
    [RequestFormLimits(MultipartBodyLengthLimit = ImageUploadFormAttribute.MaxRequestBytes)]
    [ImageUploadForm]
    [ProducesResponseType<ProductImageDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public async Task<ProductImageDto> UploadImage(string barcode, IFormFile? file, CancellationToken cancellationToken)
    {
        await using var content = file?.OpenReadStream();
        var upload = file is null || content is null
            ? null
            : new ProductImageUpload(content, file.Length, Path.GetExtension(file.FileName), file.ContentType);
        return await productImages.UploadAsync(barcode, upload, cancellationToken);
    }
}
