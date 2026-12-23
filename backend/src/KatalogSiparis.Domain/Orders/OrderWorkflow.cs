using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.Domain.Orders;

/// <summary>
/// Sipariş durum makinesi ve kimin hangi geçişi yapabileceği (D-039, D-044). Kural yalnızca burada.
/// Akış: Taslak → Gönderildi → Onaylandı → Hazırlanıyor → Sevk edildi → Teslim edildi.
/// Teslim edilmeden önceki her aşamadan İptal. Teslim edildi ve İptal son durumdur.
/// </summary>
public static class OrderWorkflow
{
    private static readonly Dictionary<OrderStatus, OrderStatus[]> Next = new()
    {
        [OrderStatus.Draft] = [OrderStatus.Submitted, OrderStatus.Cancelled],
        [OrderStatus.Submitted] = [OrderStatus.Approved, OrderStatus.Cancelled],
        [OrderStatus.Approved] = [OrderStatus.Preparing, OrderStatus.Cancelled],
        [OrderStatus.Preparing] = [OrderStatus.Shipped, OrderStatus.Cancelled],
        [OrderStatus.Shipped] = [OrderStatus.Delivered, OrderStatus.Cancelled],
        [OrderStatus.Delivered] = [],
        [OrderStatus.Cancelled] = [],
    };

    /// <summary>Rolden bağımsız, durum makinesinin izin verdiği sonraki durumlar.</summary>
    public static IReadOnlyList<OrderStatus> NextStatuses(OrderStatus from) =>
        Next.TryGetValue(from, out var next) ? next : [];

    public static bool CanTransition(OrderStatus from, OrderStatus to) => NextStatuses(from).Contains(to);

    /// <summary>
    /// Bu rol bu geçişi yapabilir mi? Admin ve Personel geçerli her geçişi yapar.
    /// Satış Temsilcisi yalnızca kendi oluşturduğu Taslak siparişi gönderir veya iptal eder.
    /// Bayi yalnızca Gönderildi durumundaki (henüz onaylanmamış) siparişi iptal eder; siparişi kimin girdiğine bakılmaz.
    /// Siparişin bayinin kendi müşterisine ait olduğunu bu sınıf bilmez, çağıran sorguda sağlar (OrderAccess).
    /// </summary>
    public static bool IsAllowed(UserRole role, bool createdByUser, OrderStatus from, OrderStatus to)
    {
        if (!CanTransition(from, to))
        {
            return false;
        }

        return role switch
        {
            UserRole.Admin or UserRole.Staff => true,
            UserRole.SalesRep => createdByUser && from == OrderStatus.Draft,
            UserRole.Dealer => from == OrderStatus.Submitted && to == OrderStatus.Cancelled,
            _ => false,
        };
    }

    /// <summary>Kullanıcıya gösterilecek düğmeler: rolün yapabildiği sonraki durumlar.</summary>
    public static IReadOnlyList<OrderStatus> AllowedFor(UserRole? role, bool createdByUser, OrderStatus from) =>
        role is { } r ? [.. NextStatuses(from).Where(to => IsAllowed(r, createdByUser, from, to))] : [];
}
