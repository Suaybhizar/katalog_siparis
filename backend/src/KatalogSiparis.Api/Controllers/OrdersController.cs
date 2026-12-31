using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Orders;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Controllers;

/// <summary>
/// Siparişler. Görünürlük nesne bazlı (OrderAccess, D-039); görünmeyen sipariş 404.
/// Durum geçişi: Admin ilerletir; Personel ve Satış Temsilcisi yönetici izniyle ilerletir, izinsizken yalnızca kendi
/// siparişini onaydan önce gönderir veya iptal eder (D-057); Bayi yalnızca Gönderildi durumundaki kendi siparişini iptal eder (D-044). Durum makinesinin izin vermediği geçiş 409.
/// </summary>
[Authorize]
public sealed class OrdersController(OrderService orders, OrderCreationService creation) : ApiControllerBase
{
    /// <summary>
    /// Sipariş oluşturur ve Gönderildi durumuna getirir (D-040). Fiyat ve toplamlar sunucuda hesaplanır.
    /// Aynı idempotencyKey ile tekrar gönderimde yeni sipariş açılmaz, mevcut sipariş 200 ile döner;
    /// anahtar başka kullanıcınınsa 409. expectedGrandTotal verilir ve sunucunun toplamından farklıysa sipariş açılmaz:
    /// 409, code "price-changed" ve currentGrandTotal (D-051). Bayi yalnızca kendi müşterisi adına
    /// sipariş verir: customerId boş bırakılabilir, başka müşteri 403 alır; iskonto giremez (400).
    /// </summary>
    [HttpPost]
    [ProducesResponseType<OrderDto>(StatusCodes.Status201Created)]
    [ProducesResponseType<OrderDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<OrderDto>> Create(CreateOrderInput input, CancellationToken cancellationToken)
    {
        var result = await creation.CreateAsync(input, cancellationToken);
        return result.Created
            ? CreatedAtAction(nameof(Get), new { id = result.Order.Id }, result.Order)
            : Ok(result.Order);
    }

    /// <summary>Sayfalı sipariş listesi (yeniden eskiye); yalnızca kullanıcının görebildiği siparişler.</summary>
    [HttpGet]
    [ProducesResponseType<PagedResult<OrderSummaryDto>>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    public Task<PagedResult<OrderSummaryDto>> List(
        int page = 1, int pageSize = Paging.DefaultPageSize, string? status = null, int? customerId = null,
        CancellationToken cancellationToken = default) =>
        orders.ListAsync(new OrderListQuery(page, pageSize, status, customerId), cancellationToken);

    /// <summary>Sipariş detayı: satırlar, sunucu toplamları, durum geçmişi ve kullanıcının yapabileceği geçişler.</summary>
    [HttpGet("{id:int}")]
    [ProducesResponseType<OrderDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public Task<OrderDto> Get(int id, CancellationToken cancellationToken) =>
        orders.GetAsync(id, cancellationToken);

    /// <summary>Durumu değiştirir ve geçmişe yazar. Güncel sipariş detayını döner.</summary>
    [HttpPost("{id:int}/status")]
    [ProducesResponseType<OrderDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public Task<OrderDto> ChangeStatus(int id, ChangeOrderStatusInput input, CancellationToken cancellationToken) =>
        orders.ChangeStatusAsync(id, input, cancellationToken);
}
