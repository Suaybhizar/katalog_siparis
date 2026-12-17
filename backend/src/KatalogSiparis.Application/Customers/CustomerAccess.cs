using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Customers;

/// <summary>
/// Nesne bazlı müşteri yetkisi (D-036). Kim hangi müşteriyi görebilir, kural yalnızca burada:
/// Admin ve Personel tümünü, Satış Temsilcisi kendisine atananları, Bayi yalnızca kendi müşterisini.
/// Başka rol veya eksik kimlik bilgisi hiçbir müşteriyi göremez.
/// Kapsam sorguya eklenir; kayıt önce okunup sonra kontrol edilmez.
/// </summary>
public sealed class CustomerAccess(IAppDbContext db, ICurrentUser currentUser)
{
    /// <summary>İsteği yapan kullanıcının görebildiği (silinmemiş) müşteriler.</summary>
    public IQueryable<Customer> Visible() => Scope(db.Customers.AsNoTracking(), currentUser);

    /// <summary>Kullanıcı bu müşteriyi görebilir mi? Müşteri yoksa da false (varlığı sızmaz).</summary>
    public Task<bool> CanSeeAsync(int customerId, CancellationToken ct) =>
        Visible().AnyAsync(c => c.Id == customerId, ct);

    public static IQueryable<Customer> Scope(IQueryable<Customer> customers, ICurrentUser user)
    {
        // Değerler yerel değişkene alınır: EF bunları SQL parametresi yapar.
        var userId = user.UserId;
        var customerId = user.CustomerId;

        return user.Role switch
        {
            UserRole.Admin or UserRole.Staff => customers,
            UserRole.SalesRep when userId is not null => customers.Where(c => c.SalesRepUserId == userId),
            UserRole.Dealer when customerId is not null => customers.Where(c => c.Id == customerId),
            _ => customers.Where(_ => false),
        };
    }
}
