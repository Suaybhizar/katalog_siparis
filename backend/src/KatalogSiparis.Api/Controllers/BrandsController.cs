using KatalogSiparis.Api.Auth;
using KatalogSiparis.Application.Catalog;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Controllers;

public sealed class BrandsController(CatalogQueryService catalog, BrandService brands) : ApiControllerBase
{
    /// <summary>Tüm markalar, Türkçe alfabe sırasıyla (az sayıda, sayfasız).</summary>
    [HttpGet]
    [ProducesResponseType<IReadOnlyList<BrandDto>>(StatusCodes.Status200OK)]
    public Task<IReadOnlyList<BrandDto>> List(CancellationToken cancellationToken) =>
        catalog.ListBrandsAsync(cancellationToken);

    [HttpPost]
    [Authorize(Policy = Policies.AdminOnly)]
    [ProducesResponseType<BrandDto>(StatusCodes.Status201Created)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<BrandDto>> Create(BrandInput input, CancellationToken cancellationToken) =>
        StatusCode(StatusCodes.Status201Created, await brands.CreateAsync(input, cancellationToken));

    /// <summary>rowVersion son okunan değer olmalı; arada değiştiyse 409.</summary>
    [HttpPut("{id:int}")]
    [Authorize(Policy = Policies.AdminOnly)]
    [ProducesResponseType<BrandDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public Task<BrandDto> Update(int id, UpdateBrandInput input, CancellationToken cancellationToken) =>
        brands.UpdateAsync(id, input, cancellationToken);

    /// <summary>Kalıcı siler; kullanımdaki marka silinemez (409).</summary>
    [HttpDelete("{id:int}")]
    [Authorize(Policy = Policies.AdminOnly)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public async Task<IActionResult> Delete(int id, CancellationToken cancellationToken)
    {
        await brands.DeleteAsync(id, cancellationToken);
        return NoContent();
    }
}
