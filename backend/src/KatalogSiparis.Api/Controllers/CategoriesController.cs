using KatalogSiparis.Application.Catalog;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Controllers;

public sealed class CategoriesController(CatalogQueryService catalog) : ApiControllerBase
{
    /// <summary>Tüm kategoriler düz liste; ağaç parentId ile kurulur (sayfasız).</summary>
    [HttpGet]
    [ProducesResponseType<IReadOnlyList<CategoryDto>>(StatusCodes.Status200OK)]
    public Task<IReadOnlyList<CategoryDto>> List(CancellationToken cancellationToken) =>
        catalog.ListCategoriesAsync(cancellationToken);
}
