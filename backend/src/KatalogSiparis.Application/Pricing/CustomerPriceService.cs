using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Application.Customers;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Pricing;

/// <summary>
/// Müşteriye özel ürün fiyatları. Yetki API'de (AdminOnly); müşteri yine de <see cref="CustomerAccess"/> kapısından geçer.
/// Fallback, <see cref="PriceResolver"/> ve <see cref="PricePriority"/> ile hesaplanır (kural yeniden yazılmaz).
/// </summary>
public sealed class CustomerPriceService(
    IAppDbContext db,
    CustomerAccess access,
    PriceResolver resolver,
    IProductSearch productSearch,
    IValidator<CustomerPriceInput> validator,
    ICurrentUser currentUser)
{
    public const string ProductNotFoundMessage = "Ürün bulunamadı.";
    public const string PriceNotFoundMessage = "Bu ürün için müşteriye özel fiyat yok.";
    public const string ConcurrentAddMessage = "Bu ürüne aynı anda başka bir özel fiyat eklendi; listeyi yenileyip tekrar deneyin.";
    public const int MaxSearchLength = 100;

    public const string CreatedAction = "Özel fiyat eklendi";
    public const string UpdatedAction = "Özel fiyat güncellendi";
    public const string DeletedAction = "Özel fiyat silindi";

    public async Task<PagedResult<CustomerPriceDto>> ListAsync(
        int customerId, int page, int pageSize, string? q, CancellationToken cancellationToken = default)
    {
        Paging.Validate(page, pageSize);
        q = string.IsNullOrWhiteSpace(q) ? null : q.Trim();
        if (q is { Length: > MaxSearchLength })
        {
            throw RegistrationSupport.Invalid("q", $"Arama metni en fazla {MaxSearchLength} karakter olabilir.");
        }
        await EnsureCustomerAsync(customerId, cancellationToken);

        var products = db.Products.AsNoTracking();
        if (q is not null)
        {
            products = productSearch.Search(products, q); // Türkçe harf duyarsız (D-034)
        }
        var scope = await resolver.GetScopeAsync(customerId, cancellationToken);
        var priced = resolver.Apply(
            products.Where(p => db.CustomerProductPrices.Any(x => x.CustomerId == customerId && x.ProductId == p.Id)),
            scope);

        var total = await priced.CountAsync(cancellationToken);
        var rows = await priced
            .OrderBy(x => x.Product.Name).ThenBy(x => x.Product.Id)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .ToListAsync(cancellationToken);
        return new PagedResult<CustomerPriceDto>([.. rows.Select(ToDto)], page, pageSize, total);
    }

    public async Task<CustomerPriceDto> UpsertAsync(
        int customerId, int productId, CustomerPriceInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        await RegistrationSupport.ValidateAsync(validator, input, cancellationToken);
        await EnsureCustomerAsync(customerId, cancellationToken);
        // Silinmiş ürün query filter ile yok sayılır; pasif ürün kabul edilir.
        if (!await db.Products.AnyAsync(p => p.Id == productId, cancellationToken))
        {
            throw new NotFoundException(ProductNotFoundMessage);
        }

        var item = await db.CustomerProductPrices.SingleOrDefaultAsync(
            x => x.CustomerId == customerId && x.ProductId == productId, cancellationToken);
        AuditLog audit;
        if (item is null)
        {
            item = new CustomerProductPrice { CustomerId = customerId, ProductId = productId, Price = input.Price };
            db.CustomerProductPrices.Add(item);
            audit = NewAudit(CreatedAction, customerId, productId, null, input.Price);
        }
        else
        {
            audit = NewAudit(UpdatedAction, customerId, productId, item.Price, input.Price);
            item.Price = input.Price;
        }
        db.AuditLogs.Add(audit);
        await RegistrationSupport.SaveAsync(db, ConcurrentAddMessage, cancellationToken, item, audit);

        var scope = await resolver.GetScopeAsync(customerId, cancellationToken);
        var row = await resolver.Apply(db.Products.AsNoTracking().Where(p => p.Id == productId), scope)
            .SingleAsync(cancellationToken);
        return ToDto(row);
    }

    public async Task DeleteAsync(int customerId, int productId, CancellationToken cancellationToken = default)
    {
        await EnsureCustomerAsync(customerId, cancellationToken);
        var item = await db.CustomerProductPrices.SingleOrDefaultAsync(
            x => x.CustomerId == customerId && x.ProductId == productId, cancellationToken)
            ?? throw new NotFoundException(PriceNotFoundMessage);

        var audit = NewAudit(DeletedAction, customerId, productId, item.Price, null);
        db.CustomerProductPrices.Remove(item);
        db.AuditLogs.Add(audit);
        await RegistrationSupport.SaveAsync(db, ConcurrentAddMessage, cancellationToken, item, audit);
    }

    private async Task EnsureCustomerAsync(int customerId, CancellationToken cancellationToken)
    {
        if (!await access.CanSeeAsync(customerId, cancellationToken))
        {
            throw new NotFoundException(CustomerService.NotFoundMessage);
        }
    }

    // Özel fiyat yokmuş gibi çözülen fiyat; özel fiyat satırın kendi Price'ıdır.
    private static CustomerPriceDto ToDto(PricedProduct x)
    {
        var fallback = PricePriority.Pick(null, x.CustomerList, x.DefaultList, x.Product.BasePrice);
        return new CustomerPriceDto(
            x.Product.Id, x.Product.Barcode, x.Product.Name, x.BrandName,
            x.Special ?? 0m, fallback.Price, fallback.Source.ToString());
    }

    private AuditLog NewAudit(string action, int customerId, int productId, decimal? oldPrice, decimal? newPrice) => new()
    {
        UserId = currentUser.UserId,
        Action = action,
        Entity = nameof(CustomerProductPrice),
        EntityId = $"{customerId}:{productId}",
        OldValues = oldPrice is null ? null : RegistrationSupport.ToAuditJson(new { Price = oldPrice }),
        NewValues = newPrice is null ? null : RegistrationSupport.ToAuditJson(new { Price = newPrice }),
        Ip = currentUser.IpAddress,
    };
}
