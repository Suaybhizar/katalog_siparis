using KatalogSiparis.Api.Auth;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Pricing;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Controllers;

/// <summary>
/// Fiyat listeleri ve liste kalemleri. Okuma: Admin ve Personel (temsilci ve bayi toplu liste fiyatlarını görmez,
/// kendi fiyatlarını katalogda görür; D-032). Yazma: yalnızca admin.
/// </summary>
[Authorize]
[Route("api/v1/price-lists")]
public sealed class PriceListsController(PriceListService priceLists) : ApiControllerBase
{
    /// <summary>Varsayılan liste önce, sonra ada göre.</summary>
    [HttpGet]
    [Authorize(Policy = Policies.StaffOrAdmin)]
    [ProducesResponseType<PagedResult<PriceListDto>>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    public Task<PagedResult<PriceListDto>> List(
        int page = 1, int pageSize = Paging.DefaultPageSize, CancellationToken cancellationToken = default) =>
        priceLists.ListAsync(page, pageSize, cancellationToken);

    [HttpGet("{id:int}")]
    [Authorize(Policy = Policies.StaffOrAdmin)]
    [ProducesResponseType<PriceListDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public Task<PriceListDto> Get(int id, CancellationToken cancellationToken) =>
        priceLists.GetAsync(id, cancellationToken);

    /// <summary>isDefault true ise önceki varsayılan liste aynı işlemde bırakılır.</summary>
    [HttpPost]
    [Authorize(Policy = Policies.AdminOnly)]
    [ProducesResponseType<PriceListDto>(StatusCodes.Status201Created)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<PriceListDto>> Create(PriceListInput input, CancellationToken cancellationToken)
    {
        var list = await priceLists.CreateAsync(input, cancellationToken);
        return CreatedAtAction(nameof(Get), new { id = list.Id }, list);
    }

    /// <summary>rowVersion son okunan değer olmalı; arada değiştiyse 409. Varsayılan liste bırakılamaz (400).</summary>
    [HttpPut("{id:int}")]
    [Authorize(Policy = Policies.AdminOnly)]
    [ProducesResponseType<PriceListDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public Task<PriceListDto> Update(int id, UpdatePriceListInput input, CancellationToken cancellationToken) =>
        priceLists.UpdateAsync(id, input, cancellationToken);

    /// <summary>Varsayılan veya aktif müşteriye atanmış liste silinemez (409). Kalemleri de silinir.</summary>
    [HttpDelete("{id:int}")]
    [Authorize(Policy = Policies.AdminOnly)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public async Task<IActionResult> Delete(int id, CancellationToken cancellationToken)
    {
        await priceLists.DeleteAsync(id, cancellationToken);
        return NoContent();
    }

    /// <summary>Listedeki fiyatlar. q: ürün adı/marka (Türkçe duyarsız), barkod başlangıcı.</summary>
    [HttpGet("{id:int}/items")]
    [Authorize(Policy = Policies.StaffOrAdmin)]
    [ProducesResponseType<PagedResult<PriceListItemDto>>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public Task<PagedResult<PriceListItemDto>> ListItems(
        int id, int page = 1, int pageSize = Paging.DefaultPageSize, string? q = null,
        CancellationToken cancellationToken = default) =>
        priceLists.ListItemsAsync(id, page, pageSize, q, cancellationToken);

    /// <summary>Ürünün liste fiyatını ekler veya günceller (KDV hariç).</summary>
    [HttpPut("{id:int}/items/{productId:int}")]
    [Authorize(Policy = Policies.AdminOnly)]
    [ProducesResponseType<PriceListItemDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public Task<PriceListItemDto> UpsertItem(
        int id, int productId, PriceListItemInput input, CancellationToken cancellationToken) =>
        priceLists.UpsertItemAsync(id, productId, input, cancellationToken);

    [HttpDelete("{id:int}/items/{productId:int}")]
    [Authorize(Policy = Policies.AdminOnly)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> DeleteItem(int id, int productId, CancellationToken cancellationToken)
    {
        await priceLists.DeleteItemAsync(id, productId, cancellationToken);
        return NoContent();
    }
}
