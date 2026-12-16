namespace KatalogSiparis.Domain.Enums;

/// <summary>Geçiş kuralları Faz 5'te eklenecek.</summary>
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
