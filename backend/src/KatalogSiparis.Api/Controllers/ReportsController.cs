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
    /// <c>months</c> aynı günlerin aylık toplamlarını verir.
    /// </summary>
    [HttpGet("order-summary")]
    [ProducesResponseType<OrderSummaryReportDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    public Task<OrderSummaryReportDto> OrderSummary(
        DateOnly? from, DateOnly? to, CancellationToken cancellationToken) =>
        reports.GetOrderSummaryAsync(from, to, cancellationToken);

    /// <summary>
    /// Müşteri bazlı satış: <paramref name="from"/>–<paramref name="to"/> (yyyy-MM-dd, iki uç dahil, Europe/Istanbul
    /// günü) arasında KDV dahil tutara göre ilk <paramref name="limit"/> müşteri (1–100, varsayılan 20). Toplamlar
    /// aralığın tamamınındır; iptal edilen siparişler sayılmaz. En fazla 366 gün.
    /// </summary>
    [HttpGet("customer-sales")]
    [ProducesResponseType<CustomerSalesReportDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    public Task<CustomerSalesReportDto> CustomerSales(
        DateOnly? from, DateOnly? to, int limit = SalesRanking.DefaultLimit,
        CancellationToken cancellationToken = default) =>
        reports.GetCustomerSalesAsync(from, to, limit, cancellationToken);

    /// <summary>
    /// En çok satan ürünler: <paramref name="from"/>–<paramref name="to"/> (yyyy-MM-dd, iki uç dahil, Europe/Istanbul
    /// günü) arasında ilk <paramref name="limit"/> ürün (1–100, varsayılan 20). <paramref name="sort"/>:
    /// <c>amount</c> (KDV hariç tutar, varsayılan) veya <c>quantity</c> (adet). Toplamlar aralığın tamamınındır;
    /// iptal edilen siparişler sayılmaz. En fazla 366 gün.
    /// </summary>
    [HttpGet("top-products")]
    [ProducesResponseType<TopProductsReportDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    public Task<TopProductsReportDto> TopProducts(
        DateOnly? from, DateOnly? to, string? sort, int limit = SalesRanking.DefaultLimit,
        CancellationToken cancellationToken = default) =>
        reports.GetTopProductsAsync(from, to, sort, limit, cancellationToken);
}
