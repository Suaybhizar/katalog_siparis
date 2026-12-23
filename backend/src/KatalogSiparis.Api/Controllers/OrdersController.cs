using KatalogSiparis.Application.Orders;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Controllers;

/// <summary>
/// Siparişler. Görünürlük nesne bazlı (OrderAccess, D-039); görünmeyen sipariş 404.
/// Durum geçişi: Admin ve Personel ilerletir; Satış Temsilcisi yalnızca kendi Taslak siparişini gönderir veya
/// iptal eder; Bayi değiştiremez (403). Durum makinesinin izin vermediği geçiş 409.
/// </summary>
[Authorize]
public sealed class OrdersController(OrderService orders) : ApiControllerBase
{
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
