using KatalogSiparis.Api.Auth;
using KatalogSiparis.Application.DataExport;
using KatalogSiparis.Application.DataImport;
using KatalogSiparis.Domain.Enums;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace KatalogSiparis.Api.Controllers;

/// <summary>
/// Excel (.xlsx) indirme. Tarihler Istanbul günü, iki uç dahil, en fazla 366 gün. 20.000 satırı aşan dosya
/// eksik inmez, 409 döner.
/// </summary>
[Authorize]
[EnableRateLimiting(RateLimits.Export)]
[Route("api/v1/exports")]
[ProducesResponseType<FileContentResult>(StatusCodes.Status200OK, ExcelUpload.ExcelContentType)]
[ProducesResponseType<ProblemDetails>(StatusCodes.Status401Unauthorized)]
[ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
[ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
[ProducesResponseType<ProblemDetails>(StatusCodes.Status429TooManyRequests)]
public sealed class ExportsController(ExportService exports) : ApiControllerBase
{
    /// <summary>Bütün ürünler (pasifler dahil), içe aktarma şablonunun sütunlarıyla.</summary>
    [HttpGet("products.xlsx")]
    [Authorize(Policy = Policies.AdminOnly)]
    public async Task<IActionResult> Products(CancellationToken cancellationToken) =>
        Excel(await exports.ProductsAsync(cancellationToken), "urunler.xlsx");

    /// <summary>Bir fiyat listesinin ürün fiyatları; aynı listeye geri yüklenebilir.</summary>
    [HttpGet("price-lists/{id:int}.xlsx")]
    [Authorize(Policy = Policies.AdminOnly)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> PriceList(int id, CancellationToken cancellationToken) =>
        Excel(await exports.PriceListAsync(id, cancellationToken), $"fiyat-listesi-{id}.xlsx");

    /// <summary>Müşteriler, kişisel bilgileriyle. Her indirme denetim kaydına yazılır (KVKK).</summary>
    [HttpGet("customers.xlsx")]
    [Authorize(Policy = Policies.AdminOnly)]
    public async Task<IActionResult> Customers(CancellationToken cancellationToken) =>
        Excel(await exports.CustomersAsync(cancellationToken), "musteriler.xlsx");

    /// <summary>Kullanıcının görebildiği siparişler ve satırları.</summary>
    [HttpGet("orders.xlsx")]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> Orders(
        DateOnly? from, DateOnly? to, OrderStatus? status, CancellationToken cancellationToken) =>
        Excel(await exports.OrdersAsync(from, to, status, cancellationToken), "siparisler.xlsx");

    /// <summary>Sipariş özeti: günler, aylar, durumlar.</summary>
    [HttpGet("reports/order-summary.xlsx")]
    [Authorize(Policy = Policies.StaffOrAdmin)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> OrderSummary(DateOnly? from, DateOnly? to, CancellationToken cancellationToken) =>
        Excel(await exports.OrderSummaryAsync(from, to, cancellationToken), "siparis-ozeti.xlsx");

    /// <summary>Müşteri satışları; ekrandaki gibi ilk N değil, hepsi.</summary>
    [HttpGet("reports/customer-sales.xlsx")]
    [Authorize(Policy = Policies.StaffOrAdmin)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> CustomerSales(DateOnly? from, DateOnly? to, CancellationToken cancellationToken) =>
        Excel(await exports.CustomerSalesAsync(from, to, cancellationToken), "musteri-satislari.xlsx");

    /// <summary>En çok satanlar; sort: amount veya quantity.</summary>
    [HttpGet("reports/top-products.xlsx")]
    [Authorize(Policy = Policies.StaffOrAdmin)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> TopProducts(
        DateOnly? from, DateOnly? to, string? sort, CancellationToken cancellationToken) =>
        Excel(await exports.TopProductsAsync(from, to, sort, cancellationToken), "en-cok-satanlar.xlsx");

    private FileContentResult Excel(byte[] content, string fileName) => File(content, ExcelUpload.ExcelContentType, fileName);
}
