using KatalogSiparis.Api.Auth;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Customers;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Controllers;

/// <summary>
/// Müşteriler. Okuma: her rol, ama yalnızca görebildiği müşteriler (nesne bazlı yetki, CustomerAccess);
/// görünmeyen müşteri 404 döner. Yazma: yalnızca admin.
/// </summary>
[Authorize]
public sealed class CustomersController(CustomerService customers) : ApiControllerBase
{
    /// <summary>Müşteri listesi. q: kod, unvan, şehir içinde arar; vergi numarasında yalnızca başlangıç eşleşir.</summary>
    [HttpGet]
    [ProducesResponseType<PagedResult<CustomerListItemDto>>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    public Task<PagedResult<CustomerListItemDto>> List(
        int page = 1, int pageSize = Paging.DefaultPageSize, string? q = null, bool? isActive = null,
        CancellationToken cancellationToken = default) =>
        customers.ListAsync(page, pageSize, q, isActive, cancellationToken);

    /// <summary>Müşteri detayı. Görüntüleme denetim kaydına yazılır (KVKK).</summary>
    [HttpGet("{id:int}")]
    [ProducesResponseType<CustomerDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public Task<CustomerDto> Get(int id, CancellationToken cancellationToken) =>
        customers.GetAsync(id, cancellationToken);

    /// <summary>Müşteri ekler. Silinmiş bir müşterinin kodu verilirse kayıt geri getirilir; aktif kod 409.</summary>
    [HttpPost]
    [Authorize(Policy = Policies.AdminOnly)]
    [ProducesResponseType<CustomerDto>(StatusCodes.Status201Created)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<CustomerDto>> Create(CustomerInput input, CancellationToken cancellationToken)
    {
        var customer = await customers.CreateAsync(input, cancellationToken);
        return CreatedAtAction(nameof(Get), new { id = customer.Id }, customer);
    }

    /// <summary>Müşteri kodu değişmez. rowVersion son okunan değer olmalı; arada değiştiyse 409.</summary>
    [HttpPut("{id:int}")]
    [Authorize(Policy = Policies.AdminOnly)]
    [ProducesResponseType<CustomerDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public Task<CustomerDto> Update(int id, UpdateCustomerInput input, CancellationToken cancellationToken) =>
        customers.UpdateAsync(id, input, cancellationToken);

    /// <summary>Soft delete. Aktif bayi kullanıcısı bağlıysa 409.</summary>
    [HttpDelete("{id:int}")]
    [Authorize(Policy = Policies.AdminOnly)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public async Task<IActionResult> Delete(int id, CancellationToken cancellationToken)
    {
        await customers.DeleteAsync(id, cancellationToken);
        return NoContent();
    }
}
