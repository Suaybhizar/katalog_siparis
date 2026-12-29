using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Application.Common.Time;
using KatalogSiparis.Application.Orders;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Reports;

/// <summary>
/// Yönetim raporları. Yetki (Admin, Personel) controller politikasında; sorgu yine de sipariş görünürlüğüyle
/// (OrderAccess) daraltılır. İptal edilen siparişler toplamlara girmez, sipariş özetinin durum dağılımında ayrı
/// görünür; gün, siparişin oluşturulduğu Istanbul günüdür.
/// </summary>
public sealed class ReportService(IAppDbContext db, ICurrentUser currentUser)
{
    public async Task<OrderSummaryReportDto> GetOrderSummaryAsync(
        DateOnly? from, DateOnly? to, CancellationToken cancellationToken = default)
    {
        var range = ReportRange.Validate(from, to);

        // Gün gruplaması bellekte (saat dilimi kuralı SQL'e taşınmaz); yalnızca üç sütun okunur, aralık sınırlı.
        var rows = await OrdersIn(range)
            .Select(o => new OrderSummaryRow(o.CreatedAt, o.GrandTotal, o.Status))
            .ToListAsync(cancellationToken);

        return OrderSummaryReport.Build(range.From, range.To, rows);
    }

    public Task<CustomerSalesReportDto> GetCustomerSalesAsync(
        DateOnly? from, DateOnly? to, int limit, CancellationToken cancellationToken = default)
    {
        var range = ReportRange.Validate(from, to);
        ValidateLimit(limit);
        return CustomerSalesAsync(range, limit, cancellationToken);
    }

    /// <summary>Excel için: aralıktaki bütün müşteriler.</summary>
    internal Task<CustomerSalesReportDto> GetAllCustomerSalesAsync(
        DateOnly? from, DateOnly? to, CancellationToken cancellationToken) =>
        CustomerSalesAsync(ReportRange.Validate(from, to), int.MaxValue, cancellationToken);

    private async Task<CustomerSalesReportDto> CustomerSalesAsync(
        ReportRange range, int limit, CancellationToken cancellationToken)
    {
        // Müşteri başına tek satır döner; liste ve toplam aynı sorgudan geldiği için birbirini tutar.
        var rows = await SalesIn(range)
            .GroupBy(o => o.CustomerId)
            .Select(g => new CustomerSalesRow(
                g.Key, g.Count(), g.Sum(o => o.SubtotalExVat), g.Sum(o => o.GrandTotal)))
            .ToListAsync(cancellationToken);

        var top = SalesRanking.Top(rows, limit);
        var ids = top.ConvertAll(r => r.CustomerId);
        // Silinmiş müşterinin satışı da rapordadır.
        var names = await db.Customers.IgnoreQueryFilters().AsNoTracking()
            .Where(c => ids.Contains(c.Id))
            .Select(c => new { c.Id, c.Code, c.Title })
            .ToDictionaryAsync(c => c.Id, cancellationToken);

        return new CustomerSalesReportDto(
            range.From,
            range.To,
            top.ConvertAll(r => new CustomerSalesDto(
                r.CustomerId, names[r.CustomerId].Code, names[r.CustomerId].Title,
                r.OrderCount, r.SubtotalExVat, r.GrandTotal)),
            rows.Count,
            rows.Sum(r => r.OrderCount),
            rows.Sum(r => r.SubtotalExVat),
            rows.Sum(r => r.GrandTotal));
    }

    /// <param name="sort"><c>amount</c> (varsayılan) veya <c>quantity</c>.</param>
    public Task<TopProductsReportDto> GetTopProductsAsync(
        DateOnly? from, DateOnly? to, string? sort, int limit, CancellationToken cancellationToken = default)
    {
        var range = ReportRange.Validate(from, to);
        var sortBy = ParseSort(sort);
        ValidateLimit(limit);
        return TopProductsAsync(range, sortBy, limit, cancellationToken);
    }

    /// <summary>Excel için: aralıkta satılan bütün ürünler.</summary>
    internal Task<TopProductsReportDto> GetAllTopProductsAsync(
        DateOnly? from, DateOnly? to, string? sort, CancellationToken cancellationToken) =>
        TopProductsAsync(ReportRange.Validate(from, to), ParseSort(sort), int.MaxValue, cancellationToken);

    private async Task<TopProductsReportDto> TopProductsAsync(
        ReportRange range, TopProductSort sortBy, int limit, CancellationToken cancellationToken)
    {
        var rows = await SalesIn(range)
            .SelectMany(o => o.Items)
            .GroupBy(i => i.ProductId)
            .Select(g => new ProductSalesRow(
                g.Key,
                g.Select(i => i.OrderId).Distinct().Count(),
                g.Sum(i => (long)i.Quantity),
                g.Sum(i => i.LineTotalExVat)))
            .ToListAsync(cancellationToken);

        var top = SalesRanking.Top(rows, sortBy, limit);
        var ids = top.ConvertAll(r => r.ProductId);
        // Silinmiş ürünün satışı da rapordadır.
        var names = await db.Products.IgnoreQueryFilters().AsNoTracking()
            .Where(p => ids.Contains(p.Id))
            .Select(p => new { p.Id, p.Barcode, p.Name })
            .ToDictionaryAsync(p => p.Id, cancellationToken);

        return new TopProductsReportDto(
            range.From,
            range.To,
            top.ConvertAll(r => new TopProductDto(
                r.ProductId, names[r.ProductId].Barcode, names[r.ProductId].Name,
                r.OrderCount, r.Quantity, r.TotalExVat)),
            rows.Count,
            rows.Sum(r => r.Quantity),
            rows.Sum(r => r.TotalExVat));
    }

    private IQueryable<Order> OrdersIn(ReportRange range)
    {
        var (startUtc, endUtc) = (range.StartUtc, range.EndUtc);
        return OrderAccess.Scope(db.Orders.AsNoTracking(), db, currentUser)
            .Where(o => o.CreatedAt >= startUtc && o.CreatedAt < endUtc);
    }

    /// <summary>Satış sayılan siparişler: iptal dışındaki hepsi.</summary>
    private IQueryable<Order> SalesIn(ReportRange range) =>
        OrdersIn(range).Where(o => o.Status != OrderStatus.Cancelled);

    private static void ValidateLimit(int limit)
    {
        if (limit is < 1 or > SalesRanking.MaxLimit)
        {
            throw RegistrationSupport.Invalid("limit", $"Kayıt sayısı 1 ile {SalesRanking.MaxLimit} arasında olmalıdır.");
        }
    }

    private static TopProductSort ParseSort(string? sort) => sort switch
    {
        null or "" or "amount" => TopProductSort.Amount,
        "quantity" => TopProductSort.Quantity,
        _ => throw RegistrationSupport.Invalid("sort", "Sıralama 'amount' veya 'quantity' olmalıdır."),
    };
}
