using KatalogSiparis.Api.Auth;
using KatalogSiparis.Application.Reports;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Controllers;

/// <summary>Yönetim raporları: yalnızca Admin ve Personel.</summary>
[Authorize(Policy = Policies.StaffOrAdmin)]
public sealed class ReportsController(ReportService reports) : ApiControllerBase
{
    /// <summary>
    /// Sipariş özeti: <paramref name="from"/>–<paramref name="to"/> (yyyy-MM-dd, iki uç dahil, Europe/Istanbul günü)
    /// arasında günlere göre sipariş sayısı ve KDV dahil toplam. İptal edilen siparişler toplamlara girmez;
    /// <c>byStatus</c> içinde diğer durumlarla birlikte ayrı döner. En fazla 366 gün.
    /// </summary>
    [HttpGet("order-summary")]
    [ProducesResponseType<OrderSummaryReportDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    public Task<OrderSummaryReportDto> OrderSummary(
        DateOnly? from, DateOnly? to, CancellationToken cancellationToken) =>
        reports.GetOrderSummaryAsync(from, to, cancellationToken);
}
