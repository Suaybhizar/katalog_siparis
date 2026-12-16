using KatalogSiparis.Application.Catalog;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Controllers;

public sealed class BrandsController(CatalogQueryService catalog) : ApiControllerBase
{
    /// <summary>Tüm markalar, Türkçe alfabe sırasıyla (az sayıda, sayfasız).</summary>
    [HttpGet]
    [ProducesResponseType<IReadOnlyList<BrandDto>>(StatusCodes.Status200OK)]
    public Task<IReadOnlyList<BrandDto>> List(CancellationToken cancellationToken) =>
        catalog.ListBrandsAsync(cancellationToken);
}
