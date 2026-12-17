using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Customers;

/// <summary>Müşteri ekleme (kayıt servisi) ve güncelleme (CustomerService) için ortak adımlar.</summary>
internal static class CustomerSupport
{
    public const string PriceListNotFoundMessage = "Seçilen fiyat listesi bulunamadı.";
    public const string SalesRepNotFoundMessage = "Seçilen satış temsilcisi bulunamadı.";

    public static string? Clean(string? value) => string.IsNullOrWhiteSpace(value) ? null : value.Trim();

    /// <summary>
    /// Fiyat listesi var olmalı; temsilci varsa rolü SalesRep olmalı (yoksa 400).
    /// Yeni atanan temsilci aktif olmalı. Müşterinin mevcut temsilcisi sonradan pasif yapıldıysa ve değişmiyorsa
    /// düzenleme engellenmez (<paramref name="currentSalesRepUserId"/>).
    /// </summary>
    public static async Task EnsureReferencesAsync(
        IAppDbContext db, int? priceListId, int? salesRepUserId, CancellationToken cancellationToken,
        int? currentSalesRepUserId = null)
    {
        if (priceListId is { } listId && !await db.PriceLists.AnyAsync(p => p.Id == listId, cancellationToken))
        {
            throw RegistrationSupport.Invalid(nameof(CustomerInput.PriceListId), PriceListNotFoundMessage);
        }
        var mustBeActive = salesRepUserId != currentSalesRepUserId;
        if (salesRepUserId is { } repId
            && !await db.Users.AnyAsync(u => u.Id == repId && u.Role == UserRole.SalesRep && (u.IsActive || !mustBeActive), cancellationToken))
        {
            throw RegistrationSupport.Invalid(nameof(CustomerInput.SalesRepUserId), SalesRepNotFoundMessage);
        }
    }

    // Denetim kaydında kişisel veri (VKN/TCKN, telefon, e-posta, adres) tutulmaz; yalnızca var olup olmadığı yazılır.
    public static object Snapshot(Customer c) => new
    {
        c.Code, c.Title, c.City, c.PriceListId, c.SalesRepUserId, c.IsActive, c.IsDeleted, c.DeletedAt,
        HasTaxNumber = c.TaxNumber is not null, HasPhone = c.Phone is not null, HasEmail = c.Email is not null, HasAddress = c.Address is not null,
    };
}
