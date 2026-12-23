namespace KatalogSiparis.Domain.Enums;

/// <summary>Geçiş kuralları: <see cref="Orders.OrderWorkflow"/>.</summary>
public enum OrderStatus
{
    Draft = 1,
    Submitted = 2,
    Approved = 3,
    Preparing = 4,
    Shipped = 5,
    Delivered = 6,
    Cancelled = 7,
}
