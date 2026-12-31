using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.Domain.Orders;

/// <summary>
/// Sipariş durum makinesi ve kimin hangi geçişi yapabileceği (D-039, D-044, D-057). Kural yalnızca burada.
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
    /// Bu rol bu geçişi yönetici izni olmadan yapabilir mi? Admin geçerli her geçişi yapar.
    /// Personel ve Satış Temsilcisi yalnızca kendi oluşturduğu siparişte: Taslak'ı gönderir veya iptal eder,
    /// Gönderildi durumundakini (henüz onaylanmamış) iptal eder.
    /// Bayi yalnızca Gönderildi durumundaki (henüz onaylanmamış) siparişi iptal eder; siparişi kimin girdiğine bakılmaz.
    /// Siparişin bayinin kendi müşterisine ait olduğunu bu sınıf bilmez, çağıran sorguda sağlar (OrderAccess).
    /// </summary>
    public static bool IsAllowedByRole(UserRole role, bool createdByUser, OrderStatus from, OrderStatus to)
    {
        if (!CanTransition(from, to))
        {
            return false;
        }

        return role switch
        {
            UserRole.Admin => true,
            UserRole.Staff or UserRole.SalesRep => createdByUser
                && (from == OrderStatus.Draft || (from == OrderStatus.Submitted && to == OrderStatus.Cancelled)),
            UserRole.Dealer => from == OrderStatus.Submitted && to == OrderStatus.Cancelled,
            _ => false,
        };
    }

    /// <summary>Yönetici izni yalnızca bu rollere verilir; Admin'e gerekmez, Bayi'ye verilmez.</summary>
    public static bool CanHoldPermission(UserRole role) => role is UserRole.Staff or UserRole.SalesRep;

    /// <summary>
    /// Rolün kendi yetkisi veya yönetici izni (<paramref name="hasPermission"/>) bu geçişe yetiyor mu?
    /// İzin, durum makinesini ve siparişin görünürlüğünü (OrderAccess) genişletmez.
    /// </summary>
    public static bool IsAllowed(
        UserRole role, bool createdByUser, bool hasPermission, OrderStatus from, OrderStatus to) =>
        IsAllowedByRole(role, createdByUser, from, to)
        || (hasPermission && CanHoldPermission(role) && CanTransition(from, to));

    /// <summary>Kullanıcıya gösterilecek düğmeler: kullanıcının yapabildiği sonraki durumlar.</summary>
    public static IReadOnlyList<OrderStatus> AllowedFor(
        UserRole? role, bool createdByUser, bool hasPermission, OrderStatus from) =>
        role is { } r ? [.. NextStatuses(from).Where(to => IsAllowed(r, createdByUser, hasPermission, from, to))] : [];
}
