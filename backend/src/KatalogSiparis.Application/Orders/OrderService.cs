using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Domain.Orders;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Orders;

/// <summary>
/// Sipariş detayı ve durum geçişleri. Sıra: görünmüyorsa 404 → durum makinesi izin vermiyorsa 409
/// → rol/sahiplik izin vermiyorsa 403 (D-039, D-044). Her geçiş aynı kayıtta <c>OrderStatusHistory</c>'ye yazılır.
/// Aynı anda iki geçiş gelirse RowVersion ikincisini 409 ile reddeder.
/// </summary>
public sealed class OrderService(
    IAppDbContext db,
    ICurrentUser currentUser,
    IValidator<ChangeOrderStatusInput> validator,
    TimeProvider timeProvider)
{
    public const string NotFoundMessage = "Sipariş bulunamadı.";
    public const string ForbiddenMessage = "Bu işlem için yetkiniz yok.";
    public const string DealerCancelTooLateMessage = "Sipariş onaylandığı için iptal edemezsiniz; firmayla görüşün.";

    public static string InvalidTransitionMessage(OrderStatus from, OrderStatus to) =>
        $"Sipariş \"{Label(from)}\" durumundan \"{Label(to)}\" durumuna geçemez.";

    public async Task<OrderDto> GetAsync(int id, CancellationToken cancellationToken = default) =>
        await FindDtoAsync(id, cancellationToken) ?? throw new NotFoundException(NotFoundMessage);

    /// <summary>Görünür siparişler, yeniden eskiye. Görünmeyen müşterinin filtresi boş liste verir.</summary>
    public async Task<PagedResult<OrderSummaryDto>> ListAsync(
        OrderListQuery query, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(query);
        Paging.Validate(query.Page, query.PageSize);

        OrderStatus? status = null;
        if (!string.IsNullOrWhiteSpace(query.Status))
        {
            var text = query.Status.Trim();
            if (char.IsDigit(text[0]) || !Enum.TryParse<OrderStatus>(text, true, out var parsed)
                || !Enum.IsDefined(parsed))
            {
                throw RegistrationSupport.Invalid("status", "Geçersiz sipariş durumu.");
            }
            status = parsed;
        }

        var orders = OrderAccess.Scope(db.Orders.AsNoTracking(), db, currentUser);
        if (status is { } s)
        {
            orders = orders.Where(o => o.Status == s);
        }
        if (query.CustomerId is { } customerId)
        {
            orders = orders.Where(o => o.CustomerId == customerId);
        }

        var total = await orders.CountAsync(cancellationToken);
        var items = await orders
            .OrderByDescending(o => o.CreatedAt).ThenByDescending(o => o.Id)
            .Skip((query.Page - 1) * query.PageSize)
            .Take(query.PageSize)
            .Select(o => new OrderSummaryDto(
                o.Id,
                o.OrderNumber,
                o.CustomerId,
                // Müşteri sonradan silinmiş olsa da başlık görünsün (detayla aynı).
                db.Customers.IgnoreQueryFilters().Where(c => c.Id == o.CustomerId).Select(c => c.Title).First(),
                o.Status,
                o.CreatedAt,
                o.SubmittedAt,
                db.OrderItems.Count(i => i.OrderId == o.Id),
                db.OrderItems.Where(i => i.OrderId == o.Id).Sum(i => (int?)i.Quantity) ?? 0,
                o.SubtotalExVat,
                o.VatTotal,
                o.GrandTotal))
            .ToListAsync(cancellationToken);
        // Veritabanından gelen tarih "Z" taşımaz; istemci onu yerel saat sanmasın.
        items = [.. items.Select(o => o with
        {
            CreatedAt = AsUtc(o.CreatedAt),
            SubmittedAt = o.SubmittedAt is { } submitted ? AsUtc(submitted) : null,
        })];
        return new PagedResult<OrderSummaryDto>(items, query.Page, query.PageSize, total);
    }

    public async Task<OrderDto> ChangeStatusAsync(
        int id, ChangeOrderStatusInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        input = input with { Note = string.IsNullOrWhiteSpace(input.Note) ? null : input.Note.Trim() };
        await RegistrationSupport.ValidateAsync(validator, input, cancellationToken);
        var to = input.ToStatus!.Value;

        var order = await OrderAccess.Scope(db.Orders, db, currentUser)
            .SingleOrDefaultAsync(o => o.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);

        if (currentUser.Role is not { } role || currentUser.UserId is not { } userId)
        {
            throw new ForbiddenException(ForbiddenMessage);
        }
        if (!OrderWorkflow.CanTransition(order.Status, to))
        {
            throw new ConflictException(InvalidTransitionMessage(order.Status, to));
        }
        if (!OrderWorkflow.IsAllowed(role, order.CreatedByUserId == userId, order.Status, to))
        {
            // Bayi, ekranı açıkken onaylanan siparişi iptal etmeye çalışabilir; nedenini söyle.
            var tooLate = role == UserRole.Dealer && to == OrderStatus.Cancelled && order.Status != OrderStatus.Draft;
            throw new ForbiddenException(tooLate ? DealerCancelTooLateMessage : ForbiddenMessage);
        }

        var entry = order.ChangeStatus(to, userId, timeProvider.GetUtcNow().UtcDateTime, input.Note);
        db.OrderStatusHistory.Add(entry);
        await RegistrationSupport.SaveAsync(db, RegistrationSupport.ConcurrencyMessage, cancellationToken, order, entry);

        return await FindDtoAsync(id, cancellationToken) ?? throw new NotFoundException(NotFoundMessage);
    }

    private async Task<OrderDto?> FindDtoAsync(int id, CancellationToken cancellationToken)
    {
        var order = await OrderAccess.Scope(db.Orders.AsNoTracking(), db, currentUser)
            .Where(o => o.Id == id)
            .Select(o => new
            {
                o.Id,
                o.OrderNumber,
                o.CustomerId,
                o.Status,
                o.Note,
                o.CreatedAt,
                o.SubmittedAt,
                o.SubtotalExVat,
                o.VatTotal,
                o.GrandTotal,
                o.CreatedByUserId,
            })
            .SingleOrDefaultAsync(cancellationToken);
        if (order is null)
        {
            return null;
        }

        // Müşteri sonradan silinmiş olsa da sipariş okunabilir kalsın; ayrı sorgu, yalnızca müşteri filtresi kalkar.
        var customerTitle = await db.Customers.IgnoreQueryFilters().AsNoTracking()
            .Where(c => c.Id == order.CustomerId)
            .Select(c => c.Title)
            .SingleAsync(cancellationToken);

        var items = await db.OrderItems.AsNoTracking()
            .Where(i => i.OrderId == id)
            .OrderBy(i => i.Id)
            .Select(i => new OrderItemDto(
                i.Id, i.Barcode, i.ProductName, i.Quantity, i.UnitPriceExVat, i.VatRate,
                i.DiscountRate, i.LineDiscount, i.LineTotalExVat, i.LineVat))
            .ToListAsync(cancellationToken);

        var history = await db.OrderStatusHistory.AsNoTracking()
            .Where(h => h.OrderId == id)
            .OrderBy(h => h.ChangedAt).ThenBy(h => h.Id)
            .Select(h => new OrderStatusHistoryDto(
                h.FromStatus, h.ToStatus, h.ChangedByUserId, h.ChangedByUser!.FullName, h.ChangedAt, h.Note))
            .ToListAsync(cancellationToken);
        history = [.. history.Select(h => h with { ChangedAt = AsUtc(h.ChangedAt) })];

        var allowed = OrderWorkflow.AllowedFor(
            currentUser.Role, order.CreatedByUserId == currentUser.UserId, order.Status);

        return new OrderDto(
            order.Id, order.OrderNumber, order.CustomerId, customerTitle, order.Status, order.Note,
            AsUtc(order.CreatedAt), order.SubmittedAt is { } submitted ? AsUtc(submitted) : null, order.SubtotalExVat, order.VatTotal, order.GrandTotal,
            items, history, allowed);
    }

    /// <summary>Veritabanından Kind belirsiz gelir; JSON'a "Z" ile (UTC) yazılsın.</summary>
    private static DateTime AsUtc(DateTime value) => DateTime.SpecifyKind(value, DateTimeKind.Utc);

    internal static string Label(OrderStatus status) => status switch
    {
        OrderStatus.Draft => "Taslak",
        OrderStatus.Submitted => "Gönderildi",
        OrderStatus.Approved => "Onaylandı",
        OrderStatus.Preparing => "Hazırlanıyor",
        OrderStatus.Shipped => "Sevk edildi",
        OrderStatus.Delivered => "Teslim edildi",
        OrderStatus.Cancelled => "İptal",
        _ => status.ToString(),
    };
}
