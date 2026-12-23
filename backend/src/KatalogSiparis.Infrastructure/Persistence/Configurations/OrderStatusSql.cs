using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.Infrastructure.Persistence.Configurations;

/// <summary>Kontrol kısıtları için durum adları: 'Draft', 'Submitted', ... (enum'dan üretilir).</summary>
internal static class OrderStatusSql
{
    public static readonly string Values =
        string.Join(", ", Enum.GetNames<OrderStatus>().Select(n => $"N'{n}'"));
}
