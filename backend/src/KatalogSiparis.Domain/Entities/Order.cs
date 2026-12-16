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
}
