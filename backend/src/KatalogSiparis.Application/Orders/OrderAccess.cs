using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.Application.Orders;

/// <summary>
/// Nesne bazlı sipariş görünürlüğü (D-039). Müşteri kuralıyla aynı (D-036):
/// Admin ve Personel tüm siparişleri, Satış Temsilcisi kendisine atanmış müşterilerin siparişlerini,
/// Bayi yalnızca kendi müşterisinin siparişlerini görür. Başka rol hiçbirini.
/// Görünmeyen sipariş 404 alır (varlığı sızmaz).
/// </summary>
public static class OrderAccess
{
    public static IQueryable<Order> Scope(IQueryable<Order> orders, IAppDbContext db, ICurrentUser user)
    {
        var userId = user.UserId;
        var customerId = user.CustomerId;

        return user.Role switch
        {
            UserRole.Admin or UserRole.Staff => orders,
            UserRole.SalesRep when userId is not null =>
                orders.Where(o => db.Customers.Any(c => c.Id == o.CustomerId && c.SalesRepUserId == userId)),
            UserRole.Dealer when customerId is not null => orders.Where(o => o.CustomerId == customerId),
            _ => orders.Where(_ => false),
        };
    }
}
