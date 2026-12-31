using KatalogSiparis.Domain.Common;
using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.Domain.Entities;

public class OrderStatusHistory : BaseEntity
{
    public int OrderId { get; set; }
    public Order? Order { get; set; }

    /// <summary>İlk kayıtta boş.</summary>
    public OrderStatus? FromStatus { get; set; }
    public OrderStatus ToStatus { get; set; }

    public int ChangedByUserId { get; set; }
    public User? ChangedByUser { get; set; }

    /// <summary>
    /// Geçiş yönetici izniyle yapıldıysa izni veren Admin'in o anki kopyası; izin sonradan kalksa da değişmez (D-057).
    /// </summary>
    public int? AuthorizedByUserId { get; set; }
    public User? AuthorizedByUser { get; set; }

    /// <summary>UTC.</summary>
    public DateTime ChangedAt { get; set; }
    public string? Note { get; set; }
}
