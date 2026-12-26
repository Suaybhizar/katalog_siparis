using KatalogSiparis.Domain.Enums;
using Microsoft.AspNetCore.Authorization;

namespace KatalogSiparis.Api.Auth;

/// <summary>
/// Rol politikaları (CLAUDE.md §4). Nesne bazlı yetki (bayi yalnızca kendi kaydı) politikayla değil,
/// sorgunun kendisinde uygulanır.
/// </summary>
public static class Policies
{
    public const string AdminOnly = nameof(AdminOnly);

    /// <summary>Ürün, sipariş durumu, müşteri görüntüleme.</summary>
    public const string StaffOrAdmin = nameof(StaffOrAdmin);

    /// <summary>Sipariş girebilenler. Bayi yalnızca kendi müşterisi adına; bunu sunucu servisi denetler (D-044).</summary>
    public const string CanPlaceOrders = nameof(CanPlaceOrders);

    /// <summary>Sahada çevrimdışı çalışan temsilci: atanmış müşterilerinin fiyatlarını toplu indirir (D-050).</summary>
    public const string SalesRepOnly = nameof(SalesRepOnly);

    public static AuthorizationBuilder AddAppPolicies(this IServiceCollection services) =>
        // Varsayılan politika: kimliği doğrulanmış kullanıcı. Program.cs'te tüm controller'lara uygulanır
        // (MapControllers().RequireAuthorization()); [Authorize] unutulan uç açık kalmaz.
        services.AddAuthorizationBuilder()
            .AddPolicy(AdminOnly, p => p.RequireRole(Roles(UserRole.Admin)))
            .AddPolicy(StaffOrAdmin, p => p.RequireRole(Roles(UserRole.Admin, UserRole.Staff)))
            .AddPolicy(SalesRepOnly, p => p.RequireRole(Roles(UserRole.SalesRep)))
            .AddPolicy(CanPlaceOrders, p => p.RequireRole(Roles(UserRole.Admin, UserRole.Staff, UserRole.SalesRep, UserRole.Dealer)));

    private static string[] Roles(params UserRole[] roles) => [.. roles.Select(r => r.ToString())];
}
