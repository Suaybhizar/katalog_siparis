using System.Globalization;
using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Pricing;

/// <summary>
/// Fiyat listesi ve liste kalemleri. Yetki API'de (okuma StaffOrAdmin, yazma AdminOnly).
/// Tek varsayılan liste kuralı: yeni varsayılan, eskisini aynı işlemde bırakır (filtreli benzersiz indeks yüzünden
/// önce eski kayıt kaydedilir).
/// </summary>
public sealed class PriceListService(
    IAppDbContext db,
    IProductSearch productSearch,
    IValidator<PriceListInput> createValidator,
    IValidator<UpdatePriceListInput> updateValidator,
    IValidator<PriceListItemInput> itemValidator,
    ICurrentUser currentUser,
    TimeProvider timeProvider)
{
    public const string NotFoundMessage = "Fiyat listesi bulunamadı.";
    public const string ProductNotFoundMessage = "Ürün bulunamadı.";
    public const string ItemNotFoundMessage = "Bu ürünün listede fiyatı yok.";
    public const string DuplicateNameMessage = "Bu adla bir fiyat listesi zaten var.";
    public const string DefaultDeleteMessage = "Varsayılan fiyat listesi silinemez; önce başka bir listeyi varsayılan yapın.";
    public const string DefaultRemoveMessage = "Varsayılan listeyi kaldırmak için başka bir listeyi varsayılan yapın.";
    public const int MaxSearchLength = 100;

    public const string CreatedAction = "Fiyat listesi eklendi";
    public const string UpdatedAction = "Fiyat listesi güncellendi";
    public const string DeletedAction = "Fiyat listesi silindi";
    public const string ItemCreatedAction = "Liste fiyatı eklendi";
    public const string ItemUpdatedAction = "Liste fiyatı güncellendi";
    public const string ItemDeletedAction = "Liste fiyatı silindi";

    public static string AssignedMessage(int count) =>
        $"Bu fiyat listesi {count} müşteriye atanmış; önce müşterilerin listesini değiştirin.";

    // ---------- Listeler ----------

    public async Task<PagedResult<PriceListDto>> ListAsync(int page, int pageSize, CancellationToken cancellationToken = default)
    {
        Paging.Validate(page, pageSize);
        var total = await db.PriceLists.CountAsync(cancellationToken);
        var ordered = db.PriceLists.AsNoTracking()
            .OrderByDescending(p => p.IsDefault).ThenBy(p => p.Name).ThenBy(p => p.Id)
            .Skip((page - 1) * pageSize)
            .Take(pageSize);
        var rows = await Rows(ordered).ToListAsync(cancellationToken);
        return new PagedResult<PriceListDto>([.. rows.Select(ToDto)], page, pageSize, total);
    }

    public async Task<PriceListDto> GetAsync(int id, CancellationToken cancellationToken = default) =>
        await FindDtoAsync(id, cancellationToken) ?? throw new NotFoundException(NotFoundMessage);

    public async Task<PriceListDto> CreateAsync(PriceListInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        input = input with { Name = input.Name?.Trim() ?? "" };
        await RegistrationSupport.ValidateAsync(createValidator, input, cancellationToken);
        await EnsureNameFreeAsync(input.Name, null, cancellationToken);

        var list = new PriceList
        {
            Name = input.Name,
            IsDefault = input.IsDefault,
            ValidFrom = ToUtc(input.ValidFrom),
            ValidTo = ToUtc(input.ValidTo),
        };
        await db.ExecuteInTransactionAsync(async () =>
        {
            if (input.IsDefault)
            {
                await DemoteDefaultAsync(null, cancellationToken);
            }
            db.PriceLists.Add(list);
            await SaveAsync(cancellationToken, list);

            var audit = ListAudit(CreatedAction, list.Id, null, Snapshot(list));
            db.AuditLogs.Add(audit);
            await SaveAsync(cancellationToken, audit);
        }, cancellationToken);
        return await FindDtoAsync(list.Id, cancellationToken) ?? throw new NotFoundException(NotFoundMessage);
    }

    public async Task<PriceListDto> UpdateAsync(int id, UpdatePriceListInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        input = input with { Name = input.Name?.Trim() ?? "" };
        await RegistrationSupport.ValidateAsync(updateValidator, input, cancellationToken);

        var list = await db.PriceLists.SingleOrDefaultAsync(p => p.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);
        if (list.IsDefault && !input.IsDefault)
        {
            throw RegistrationSupport.Invalid(nameof(input.IsDefault), DefaultRemoveMessage);
        }
        // Okunan sürüm eskiyse (hiçbir alan değişmese bile) çakışma.
        if (!list.RowVersion.AsSpan().SequenceEqual(input.RowVersion))
        {
            throw new ConflictException(RegistrationSupport.ConcurrencyMessage);
        }
        await EnsureNameFreeAsync(input.Name, id, cancellationToken);

        var oldValues = Snapshot(list);
        var becomesDefault = input.IsDefault && !list.IsDefault;
        db.Entry(list).Property(p => p.RowVersion).OriginalValue = input.RowVersion;

        async Task ApplyAsync()
        {
            list.Name = input.Name;
            list.IsDefault = input.IsDefault;
            list.ValidFrom = ToUtc(input.ValidFrom);
            list.ValidTo = ToUtc(input.ValidTo);
            var audit = ListAudit(UpdatedAction, id, oldValues, Snapshot(list));
            db.AuditLogs.Add(audit);
            await SaveAsync(cancellationToken, list, audit);
        }

        if (becomesDefault)
        {
            await db.ExecuteInTransactionAsync(async () =>
            {
                await DemoteDefaultAsync(id, cancellationToken);
                await ApplyAsync();
            }, cancellationToken);
        }
        else
        {
            await ApplyAsync();
        }
        return await FindDtoAsync(id, cancellationToken) ?? throw new NotFoundException(NotFoundMessage);
    }

    /// <summary>
    /// Hard delete. Varsayılan liste ve silinmemiş müşteriye atanmış liste silinemez (409). Yalnızca silinmiş
    /// müşterilere atanmışsa onların liste bağı kaldırılır; tüm kalemler (silinmiş ürünlerinki dahil) silinir.
    /// </summary>
    public async Task DeleteAsync(int id, CancellationToken cancellationToken = default)
    {
        var list = await db.PriceLists.SingleOrDefaultAsync(p => p.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);
        if (list.IsDefault)
        {
            throw new ConflictException(DefaultDeleteMessage);
        }

        var customers = await db.Customers.IgnoreQueryFilters()
            .Where(c => c.PriceListId == id)
            .ToListAsync(cancellationToken);
        var activeCount = customers.Count(c => !c.IsDeleted);
        if (activeCount > 0)
        {
            throw new ConflictException(AssignedMessage(activeCount));
        }
        foreach (var customer in customers)
        {
            customer.PriceListId = null;
        }

        var items = await db.PriceListItems.IgnoreQueryFilters()
            .Where(i => i.PriceListId == id)
            .ToListAsync(cancellationToken);
        db.PriceListItems.RemoveRange(items);

        var audit = ListAudit(DeletedAction, id, Snapshot(list), new
        {
            ClearedDeletedCustomers = customers.Count,
            DeletedItems = items.Count,
        });
        db.PriceLists.Remove(list);
        db.AuditLogs.Add(audit);
        await SaveAsync(cancellationToken, [list, audit, .. customers, .. items]);
    }

    // ---------- Kalemler ----------

    public async Task<PagedResult<PriceListItemDto>> ListItemsAsync(
        int id, int page, int pageSize, string? q, CancellationToken cancellationToken = default)
    {
        Paging.Validate(page, pageSize);
        q = string.IsNullOrWhiteSpace(q) ? null : q.Trim();
        if (q is { Length: > MaxSearchLength })
        {
            throw RegistrationSupport.Invalid("q", $"Arama metni en fazla {MaxSearchLength} karakter olabilir.");
        }
        await EnsureListExistsAsync(id, cancellationToken);

        // Silinmiş ürünlerin kalemleri ve ürünleri filtreyle zaten görünmez.
        var products = db.Products.AsNoTracking();
        if (q is not null)
        {
            products = productSearch.Search(products, q); // Türkçe harf duyarsız (D-034)
        }
        var query = from i in db.PriceListItems.AsNoTracking()
                    where i.PriceListId == id
                    join p in products on i.ProductId equals p.Id
                    select new { i.ProductId, p.Barcode, p.Name, BrandName = p.Brand!.Name, p.BasePrice, i.Price };

        var total = await query.CountAsync(cancellationToken);
        var items = await query
            .OrderBy(x => x.Name).ThenBy(x => x.ProductId)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .Select(x => new PriceListItemDto(x.ProductId, x.Barcode, x.Name, x.BrandName, x.BasePrice, x.Price))
            .ToListAsync(cancellationToken);
        return new PagedResult<PriceListItemDto>(items, page, pageSize, total);
    }

    public async Task<PriceListItemDto> UpsertItemAsync(
        int id, int productId, PriceListItemInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        await RegistrationSupport.ValidateAsync(itemValidator, input, cancellationToken);
        await EnsureListExistsAsync(id, cancellationToken);
        // Silinmiş ürün query filter ile yok sayılır; pasif ürün kabul edilir.
        if (!await db.Products.AnyAsync(p => p.Id == productId, cancellationToken))
        {
            throw new NotFoundException(ProductNotFoundMessage);
        }

        var item = await db.PriceListItems.SingleOrDefaultAsync(
            i => i.PriceListId == id && i.ProductId == productId, cancellationToken);
        AuditLog audit;
        if (item is null)
        {
            item = new PriceListItem { PriceListId = id, ProductId = productId, Price = input.Price };
            db.PriceListItems.Add(item);
            audit = ItemAudit(ItemCreatedAction, id, productId, null, input.Price);
        }
        else
        {
            audit = ItemAudit(ItemUpdatedAction, id, productId, item.Price, input.Price);
            item.Price = input.Price;
        }
        db.AuditLogs.Add(audit);
        await SaveAsync(cancellationToken, item, audit);

        return await db.PriceListItems.AsNoTracking()
            .Where(i => i.PriceListId == id && i.ProductId == productId)
            .Select(i => new PriceListItemDto(i.ProductId, i.Product!.Barcode, i.Product.Name, i.Product.Brand!.Name, i.Product.BasePrice, i.Price))
            .SingleAsync(cancellationToken);
    }

    public async Task DeleteItemAsync(int id, int productId, CancellationToken cancellationToken = default)
    {
        await EnsureListExistsAsync(id, cancellationToken);
        var item = await db.PriceListItems.SingleOrDefaultAsync(
            i => i.PriceListId == id && i.ProductId == productId, cancellationToken)
            ?? throw new NotFoundException(ItemNotFoundMessage);

        var audit = ItemAudit(ItemDeletedAction, id, productId, item.Price, null);
        db.PriceListItems.Remove(item);
        db.AuditLogs.Add(audit);
        await SaveAsync(cancellationToken, item, audit);
    }

    // ---------- Yardımcılar ----------

    private sealed record Row(
        int Id, string Name, bool IsDefault, DateTime? ValidFrom, DateTime? ValidTo, int ItemCount, int CustomerCount, byte[] RowVersion);

    // Tek sorgu: sayılar ilişkili alt sorgu; silinmiş ürün kalemleri ve silinmiş müşteriler filtreyle dışarıda.
    private IQueryable<Row> Rows(IQueryable<PriceList> lists) =>
        lists.Select(p => new Row(
            p.Id, p.Name, p.IsDefault, p.ValidFrom, p.ValidTo,
            db.PriceListItems.Count(i => i.PriceListId == p.Id),
            db.Customers.Count(c => c.PriceListId == p.Id),
            p.RowVersion));

    private PriceListDto ToDto(Row r)
    {
        var from = AsUtc(r.ValidFrom);
        var to = AsUtc(r.ValidTo);
        return new PriceListDto(
            r.Id, r.Name, r.IsDefault, from, to,
            PricePriority.IsActive(from, to, timeProvider.GetUtcNow().UtcDateTime),
            r.ItemCount, r.CustomerCount, r.RowVersion);
    }

    private async Task<PriceListDto?> FindDtoAsync(int id, CancellationToken cancellationToken)
    {
        var row = await Rows(db.PriceLists.AsNoTracking().Where(p => p.Id == id)).SingleOrDefaultAsync(cancellationToken);
        return row is null ? null : ToDto(row);
    }

    private async Task EnsureListExistsAsync(int id, CancellationToken cancellationToken)
    {
        if (!await db.PriceLists.AnyAsync(p => p.Id == id, cancellationToken))
        {
            throw new NotFoundException(NotFoundMessage);
        }
    }

    private async Task EnsureNameFreeAsync(string name, int? exceptId, CancellationToken cancellationToken)
    {
        if (await db.PriceLists.AnyAsync(p => p.Name == name && p.Id != exceptId, cancellationToken))
        {
            throw new ConflictException(DuplicateNameMessage);
        }
    }

    /// <summary>Mevcut varsayılanı (verilen liste hariç) bırakır ve hemen kaydeder; yeni varsayılan sonra yazılır.</summary>
    private async Task DemoteDefaultAsync(int? exceptId, CancellationToken cancellationToken)
    {
        var current = await db.PriceLists.SingleOrDefaultAsync(p => p.IsDefault && p.Id != exceptId, cancellationToken);
        if (current is null)
        {
            return;
        }
        var oldValues = Snapshot(current);
        current.IsDefault = false;
        var audit = ListAudit(UpdatedAction, current.Id, oldValues, Snapshot(current));
        db.AuditLogs.Add(audit);
        await SaveAsync(cancellationToken, current, audit);
    }

    private Task SaveAsync(CancellationToken cancellationToken, params object[] tracked) =>
        RegistrationSupport.SaveAsync(db, DuplicateNameMessage, cancellationToken, tracked);

    private static DateTime? ToUtc(DateTimeOffset? value) => value?.UtcDateTime;

    private static DateTime? AsUtc(DateTime? value) =>
        value is { } v ? DateTime.SpecifyKind(v, DateTimeKind.Utc) : null;

    private static object Snapshot(PriceList p) => new { p.Name, p.IsDefault, p.ValidFrom, p.ValidTo };

    private AuditLog ListAudit(string action, int id, object? oldValues, object? newValues) =>
        NewAudit(action, nameof(PriceList), id.ToString(CultureInfo.InvariantCulture), oldValues, newValues);

    private AuditLog ItemAudit(string action, int listId, int productId, decimal? oldPrice, decimal? newPrice) =>
        NewAudit(action, nameof(PriceListItem), $"{listId}:{productId}",
            oldPrice is null ? null : new { Price = oldPrice }, newPrice is null ? null : new { Price = newPrice });

    private AuditLog NewAudit(string action, string entity, string entityId, object? oldValues, object? newValues) => new()
    {
        UserId = currentUser.UserId,
        Action = action,
        Entity = entity,
        EntityId = entityId,
        OldValues = oldValues is null ? null : RegistrationSupport.ToAuditJson(oldValues),
        NewValues = newValues is null ? null : RegistrationSupport.ToAuditJson(newValues),
        Ip = currentUser.IpAddress,
    };
}
