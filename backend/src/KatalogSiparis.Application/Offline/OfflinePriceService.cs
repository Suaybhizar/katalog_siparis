using FluentValidation;
using FluentValidation.Results;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Customers;
using KatalogSiparis.Application.Pricing;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Offline;

/// <summary>
/// Satış Temsilcisinin telefonuna inecek müşteri fiyatları (D-050). Kapsam <see cref="CustomerAccess"/>,
/// öncelik <see cref="PricePriority"/> ile; ikisi de katalogdakiyle aynı kuraldır. Sorgu sayısı müşteri sayısından bağımsızdır.
/// </summary>
public sealed class OfflinePriceService(IAppDbContext db, CustomerAccess customerAccess, TimeProvider timeProvider)
{
    /// <summary>Her müşteri binlerce fiyat taşıyabilir; genel sınırdan (100) düşüktür.</summary>
    public const int MaxPageSize = 20;

    public const int DefaultPageSize = 10;

    public async Task<PagedResult<OfflineCustomerDto>> ListAsync(int page, int pageSize, CancellationToken ct)
    {
        Paging.Validate(page, pageSize);
        if (pageSize > MaxPageSize)
        {
            throw new ValidationException([new ValidationFailure("pageSize", $"Sayfa boyutu 1 ile {MaxPageSize} arasında olmalıdır.")]);
        }

        var visible = customerAccess.Visible().Where(c => c.IsActive);
        var total = await visible.CountAsync(ct);
        var customers = await visible
            .OrderBy(c => c.Id)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .Select(c => new { c.Id, c.Code, c.Title, c.City, c.PriceListId })
            .ToListAsync(ct);

        var customerIds = customers.ConvertAll(c => c.Id);
        var special = (await db.CustomerProductPrices.AsNoTracking()
                .Where(x => customerIds.Contains(x.CustomerId) && x.Product!.IsActive)
                .Select(x => new { x.CustomerId, x.Product!.Barcode, x.Price })
                .ToListAsync(ct))
            .ToLookup(x => x.CustomerId, x => (x.Barcode, x.Price));

        var now = timeProvider.GetUtcNow().UtcDateTime;
        var assignedIds = customers.Where(c => c.PriceListId is not null).Select(c => c.PriceListId!.Value).Distinct().ToList();
        var activeListIds = (await db.PriceLists.AsNoTracking()
                .Where(l => assignedIds.Contains(l.Id))
                .Select(l => new { l.Id, l.ValidFrom, l.ValidTo })
                .ToListAsync(ct))
            .Where(l => PricePriority.IsActive(l.ValidFrom, l.ValidTo, now))
            .Select(l => l.Id)
            .ToList();
        var listPrices = (await db.PriceListItems.AsNoTracking()
                .Where(x => activeListIds.Contains(x.PriceListId) && x.Product!.IsActive)
                .Select(x => new { x.PriceListId, x.Product!.Barcode, x.Price })
                .ToListAsync(ct))
            .ToLookup(x => x.PriceListId, x => (x.Barcode, x.Price));

        var items = customers.ConvertAll(c => new OfflineCustomerDto(
            c.Id,
            c.Code,
            c.Title,
            c.City,
            Resolve(special[c.Id], c.PriceListId is { } listId ? listPrices[listId] : [])));
        return new PagedResult<OfflineCustomerDto>(items, page, pageSize, total);
    }

    /// <summary>Özel fiyat ile müşteri listesini tek satıra indirir; barkoda göre sıralı.</summary>
    public static IReadOnlyList<OfflinePriceDto> Resolve(
        IEnumerable<(string Barcode, decimal Price)> special, IEnumerable<(string Barcode, decimal Price)> customerList)
    {
        var specials = special.ToDictionary(x => x.Barcode, x => x.Price, StringComparer.Ordinal);
        var list = customerList.ToDictionary(x => x.Barcode, x => x.Price, StringComparer.Ordinal);
        return specials.Keys.Union(list.Keys, StringComparer.Ordinal)
            .Order(StringComparer.Ordinal)
            .Select(barcode =>
            {
                // İki kaynaktan en az biri dolu: temel fiyata düşülmez.
                var resolved = PricePriority.Pick(Find(specials, barcode), Find(list, barcode), null, 0m);
                return new OfflinePriceDto(barcode, resolved.Price, resolved.Source);
            })
            .ToList();
    }

    private static decimal? Find(Dictionary<string, decimal> prices, string barcode) =>
        prices.TryGetValue(barcode, out var price) ? price : null;
}
