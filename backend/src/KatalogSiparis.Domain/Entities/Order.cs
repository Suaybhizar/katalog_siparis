using KatalogSiparis.Domain.Common;
using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.Domain.Entities;

/// <summary>Toplamları her zaman sunucu hesaplar.</summary>
public class Order : BaseEntity, ISoftDeletable, IHasRowVersion
{
    /// <summary>Okunabilir numara, ör. SP-2026-000123.</summary>
    public required string OrderNumber { get; set; }

    public int CustomerId { get; set; }
    public Customer? Customer { get; set; }

    public int CreatedByUserId { get; set; }
    public User? CreatedByUser { get; set; }

    public OrderStatus Status { get; set; } = OrderStatus.Draft;
    public string? Note { get; set; }

    public decimal SubtotalExVat { get; set; }
    public decimal VatTotal { get; set; }
    public decimal GrandTotal { get; set; }

    /// <summary>UTC.</summary>
    public DateTime? SubmittedAt { get; set; }

    /// <summary>Çift gönderimde ikinci siparişin oluşmasını engeller.</summary>
    public string? IdempotencyKey { get; set; }

    public bool IsDeleted { get; set; }
    public DateTime? DeletedAt { get; set; }
    public byte[] RowVersion { get; set; } = [];

    public ICollection<OrderItem> Items { get; } = [];
    public ICollection<OrderStatusHistory> StatusHistory { get; } = [];

    /// <summary>
    /// Durumu değiştirir ve geçmişe yazar. Yetki kontrolü çağıranın işidir; burada yalnızca
    /// durum makinesi (<see cref="Orders.OrderWorkflow"/>) korunur. <paramref name="authorizedByUserId"/>:
    /// geçiş yönetici izniyle yapıldıysa izni veren Admin (D-057).
    /// </summary>
    public OrderStatusHistory ChangeStatus(
        OrderStatus to, int changedByUserId, DateTime utcNow, string? note, int? authorizedByUserId = null)
    {
        if (!Orders.OrderWorkflow.CanTransition(Status, to))
        {
            throw new InvalidOperationException($"Geçersiz durum geçişi: {Status} → {to}.");
        }

        var entry = new OrderStatusHistory
        {
            OrderId = Id,
            FromStatus = Status,
            ToStatus = to,
            ChangedByUserId = changedByUserId,
            AuthorizedByUserId = authorizedByUserId,
            ChangedAt = utcNow,
            Note = note,
        };
        StatusHistory.Add(entry);
        Status = to;
        if (to == OrderStatus.Submitted)
        {
            SubmittedAt = utcNow;
        }
        return entry;
    }
}
