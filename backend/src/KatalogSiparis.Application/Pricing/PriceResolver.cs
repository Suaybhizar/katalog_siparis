using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Pricing;

/// <summary>Fiyat çözümünde kullanılacak müşteri ve o an geçerli listeler.</summary>
public sealed record PricingScope(int? CustomerId, int? CustomerListId, int? DefaultListId)
{
    public static readonly PricingScope Empty = new(null, null, null);
}

/// <summary>
/// Sunucu tarafı fiyat çözümü (D-032). Yetki kontrolü burada yapılmaz: çağıran, müşteriye erişimi önceden doğrular.
/// </summary>
public sealed class PriceResolver(IAppDbContext db, TimeProvider timeProvider)
{
    /// <summary>
    /// Müşterinin listesini ve varsayılan listeyi, yalnızca şu an geçerliyse kapsama alır.
    /// Müşteri yoksa (veya silinmişse) <see cref="NotFoundException"/>.
    /// </summary>
    public async Task<PricingScope> GetScopeAsync(int? customerId, CancellationToken ct)
    {
        var now = timeProvider.GetUtcNow().UtcDateTime;

        int? assignedListId = null;
        if (customerId is { } id)
        {
            var customer = await db.Customers.AsNoTracking()
                .Where(c => c.Id == id)
                .Select(c => new { c.PriceListId })
                .SingleOrDefaultAsync(ct)
                ?? throw new NotFoundException("Müşteri bulunamadı.");
            assignedListId = customer.PriceListId;
        }

        var lists = await db.PriceLists.AsNoTracking()
            .Where(l => l.IsDefault || l.Id == assignedListId)
            .Select(l => new { l.Id, l.IsDefault, l.ValidFrom, l.ValidTo })
            .ToListAsync(ct);

        int? ActiveId(Func<int, bool, bool> match) =>
            lists.Find(l => match(l.Id, l.IsDefault)) is { } l && PricePriority.IsActive(l.ValidFrom, l.ValidTo, now) ? l.Id : null;

        var customerListId = assignedListId is null ? null : ActiveId((listId, _) => listId == assignedListId);
        var defaultListId = ActiveId((_, isDefault) => isDefault);

        return new PricingScope(customerId, customerListId, defaultListId);
    }

    /// <summary>Ürünlere fiyat adaylarını ekler. Sorgu tek SQL'dir; sıralama <see cref="PricedProduct.EffectivePrice"/> ile yapılabilir.</summary>
    public IQueryable<PricedProduct> Apply(IQueryable<Product> products, PricingScope scope)
    {
        var customerId = scope.CustomerId;
        var customerListId = scope.CustomerListId;
        var defaultListId = scope.DefaultListId;

        return products.Select(p => new PricedProduct
        {
            Product = p,
            BrandName = p.Brand!.Name,
            CategoryName = p.Category!.Name,
            Special = customerId == null
                ? null
                : db.CustomerProductPrices.Where(x => x.CustomerId == customerId && x.ProductId == p.Id).Select(x => (decimal?)x.Price).FirstOrDefault(),
            CustomerList = customerListId == null
                ? null
                : db.PriceListItems.Where(x => x.PriceListId == customerListId && x.ProductId == p.Id).Select(x => (decimal?)x.Price).FirstOrDefault(),
            DefaultList = defaultListId == null
                ? null
                : db.PriceListItems.Where(x => x.PriceListId == defaultListId && x.ProductId == p.Id).Select(x => (decimal?)x.Price).FirstOrDefault(),
        });
    }
}
