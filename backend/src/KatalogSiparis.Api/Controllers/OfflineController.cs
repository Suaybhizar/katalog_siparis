using KatalogSiparis.Api.Auth;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Offline;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Controllers;

/// <summary>
/// Çevrimdışı kullanım için toplu veri (D-050). Yalnızca Satış Temsilcisi; kapsam nesne bazlı
/// (atanmış ve aktif müşteriler) sorguda uygulanır.
/// </summary>
[Authorize(Policy = Policies.SalesRepOnly)]
public sealed class OfflineController(OfflinePriceService offlinePrices) : ApiControllerBase
{
    /// <summary>
    /// Atanmış müşterilerin genel fiyattan ayrılan fiyatları, sayfalı (pageSize en fazla 20).
    /// Listede olmayan ürünün fiyatı genel fiyattır. Kişisel veri dönmez.
    /// </summary>
    [HttpGet("customer-prices")]
    [ProducesResponseType<PagedResult<OfflineCustomerDto>>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    public Task<PagedResult<OfflineCustomerDto>> CustomerPrices(
        int page = 1, int pageSize = OfflinePriceService.DefaultPageSize,
        CancellationToken cancellationToken = default) =>
        offlinePrices.ListAsync(page, pageSize, cancellationToken);
}
