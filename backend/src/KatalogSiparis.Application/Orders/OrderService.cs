using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Domain.Orders;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Orders;

/// <summary>
/// Sipariş detayı ve durum geçişleri. Sıra: görünmüyorsa 404 → bayi ise 403 → durum makinesi izin vermiyorsa 409
/// → rol/sahiplik izin vermiyorsa 403. Her geçiş aynı kayıtta <c>OrderStatusHistory</c>'ye yazılır.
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

    public static string InvalidTransitionMessage(OrderStatus from, OrderStatus to) =>
        $"Sipariş \"{Label(from)}\" durumundan \"{Label(to)}\" durumuna geçemez.";

    public async Task<OrderDto> GetAsync(int id, CancellationToken cancellationToken = default) =>
        await FindDtoAsync(id, cancellationToken) ?? throw new NotFoundException(NotFoundMessage);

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

        if (currentUser.Role is not { } role || currentUser.UserId is not { } userId || role == UserRole.Dealer)
        {
            throw new ForbiddenException(ForbiddenMessage);
        }
        if (!OrderWorkflow.CanTransition(order.Status, to))
        {
            throw new ConflictException(InvalidTransitionMessage(order.Status, to));
        }
        if (!OrderWorkflow.IsAllowed(role, order.CreatedByUserId == userId, order.Status, to))
        {
            throw new ForbiddenException(ForbiddenMessage);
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

    private static string Label(OrderStatus status) => status switch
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
