using KatalogSiparis.Api.Auth;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Products;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Controllers;

/// <summary>Ürün yönetimi (yalnızca admin). Pasif ürünler de görünür; silinmiş ürün görünmez.</summary>
[Authorize(Policy = Policies.AdminOnly)]
[Route("api/v1/admin/products")]
public sealed class AdminProductsController(
    ProductAdminQueryService query,
    ProductAdminService products) : ApiControllerBase
{
    /// <summary>Sayfalı ürün listesi: arama, marka, kategori (alt kategoriler dahil), aktiflik.</summary>
    [HttpGet]
    [ProducesResponseType<PagedResult<AdminProductDto>>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    public Task<PagedResult<AdminProductDto>> List(
        [FromQuery] AdminProductListQuery filter, CancellationToken cancellationToken) =>
        query.ListAsync(filter, cancellationToken);

    [HttpGet("{id:int}")]
    [ProducesResponseType<AdminProductDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public Task<AdminProductDto> Get(int id, CancellationToken cancellationToken) =>
        query.GetAsync(id, cancellationToken);

    /// <summary>Ürün ekler (201). Silinmiş bir ürünün barkodu verilirse kayıt geri getirilir (200); aktif barkod 409.</summary>
    [HttpPost]
    [ProducesResponseType<AdminProductDto>(StatusCodes.Status201Created)]
    [ProducesResponseType<AdminProductDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<AdminProductDto>> Create(ProductInput input, CancellationToken cancellationToken)
    {
        var result = await products.CreateAsync(input, cancellationToken);
        var product = await query.GetAsync(result.Entity.Id, cancellationToken);
        return result.Restored ? Ok(product) : CreatedAtAction(nameof(Get), new { id = product.Id }, product);
    }

    /// <summary>Barkod değişmez. rowVersion son okunan değer olmalı; arada değiştiyse 409.</summary>
    [HttpPut("{id:int}")]
    [ProducesResponseType<AdminProductDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public async Task<AdminProductDto> Update(int id, UpdateProductInput input, CancellationToken cancellationToken)
    {
        await products.UpdateAsync(id, input, cancellationToken);
        return await query.GetAsync(id, cancellationToken);
    }

    /// <summary>Soft delete. Geçmiş siparişler etkilenmez.</summary>
    [HttpDelete("{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public async Task<IActionResult> Delete(int id, CancellationToken cancellationToken)
    {
        await products.DeleteAsync(id, cancellationToken);
        return NoContent();
    }
}
