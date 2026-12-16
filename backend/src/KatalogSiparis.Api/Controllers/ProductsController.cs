using KatalogSiparis.Application.Catalog;
using KatalogSiparis.Application.Common.Paging;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Controllers;

/// <summary>Katalog. Tüm roller okuyabilir; fiyat isteği yapanın rolüne ve müşterisine göre sunucuda çözülür.</summary>
public sealed class ProductsController(CatalogQueryService catalog) : ApiControllerBase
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
}
