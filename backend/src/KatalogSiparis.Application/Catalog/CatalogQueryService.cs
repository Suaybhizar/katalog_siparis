using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Application.Customers;
using KatalogSiparis.Application.Pricing;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Catalog;

/// <summary>
/// Katalog okuma: ürün listesi/detayı, marka ve kategori. Fiyat sunucuda çözülür (D-032).
/// Nesne bazlı yetki burada, sorgudan önce: bayi yalnızca kendi müşterisi, temsilci yalnızca atanmış müşterileri.
/// </summary>
public sealed class CatalogQueryService(
    IAppDbContext db,
    PriceResolver pricing,
    IProductSearch search,
    IImageUrlBuilder images,
    ICurrentUser currentUser,
    CustomerAccess customerAccess,
    IValidator<ProductListQuery> validator)
{
    public const string ForeignCustomerMessage = "Bu müşterinin fiyatlarını görme yetkiniz yok.";

    public async Task<PagedResult<ProductDto>> ListAsync(ProductListQuery query, CancellationToken ct)
    {
        await RegistrationSupport.ValidateAsync(validator, query, ct);
        var scope = await pricing.GetScopeAsync(await AuthorizedCustomerAsync(query.CustomerId, ct), ct);

        var products = await FilterAsync(query, ct);
        var total = await products.CountAsync(ct);

        var priced = pricing.Apply(products, scope);
        priced = query.Sort switch
        {
            ProductSorts.PriceAsc => priced.OrderBy(PricedProduct.EffectivePrice).ThenBy(x => x.Product.Name).ThenBy(x => x.Product.Id),
            ProductSorts.PriceDesc => priced.OrderByDescending(PricedProduct.EffectivePrice).ThenBy(x => x.Product.Name).ThenBy(x => x.Product.Id),
            _ => priced.OrderBy(x => x.Product.Name).ThenBy(x => x.Product.Id),
        };

        var page = await priced
            .Skip((query.Page - 1) * query.PageSize)
            .Take(query.PageSize)
            .ToListAsync(ct);

        return new PagedResult<ProductDto>(page.ConvertAll(ToDto), query.Page, query.PageSize, total);
    }

    public async Task<ProductDto> GetByBarcodeAsync(string barcode, int? customerId, CancellationToken ct)
    {
        if (customerId is <= 0)
        {
            throw RegistrationSupport.Invalid("customerId", "Müşteri geçersiz.");
        }

        var scope = await pricing.GetScopeAsync(await AuthorizedCustomerAsync(customerId, ct), ct);
        var product = await pricing.Apply(Visible().Where(p => p.Barcode == barcode), scope).SingleOrDefaultAsync(ct)
            ?? throw new NotFoundException("Ürün bulunamadı.");
        return ToDto(product);
    }

    public async Task<IReadOnlyList<BrandDto>> ListBrandsAsync(CancellationToken ct) =>
        await search.OrderBrandsByName(db.Brands.AsNoTracking())
            .Select(b => new BrandDto(b.Id, b.Name))
            .ToListAsync(ct);

    public async Task<IReadOnlyList<CategoryDto>> ListCategoriesAsync(CancellationToken ct) =>
        await db.Categories.AsNoTracking()
            .OrderBy(c => c.SortOrder).ThenBy(c => c.Name).ThenBy(c => c.Id)
            .Select(c => new CategoryDto(c.Id, c.Name, c.ParentId, c.SortOrder))
            .ToListAsync(ct);

    /// <summary>Virgülle ayrılmış barkodları ayırır; boşlukları ve tekrarları atar.</summary>
    public static IReadOnlyList<string> SplitBarcodes(string? barcodes) =>
        string.IsNullOrWhiteSpace(barcodes)
            ? []
            : barcodes.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries).Distinct(StringComparer.Ordinal).ToList();

    /// <summary>
    /// Fiyatın çözüleceği müşteri. Bayi: her zaman token'daki müşteri (istek yok sayılır).
    /// Temsilci: yalnızca kendisine atanmış müşteri, aksi 403 (müşterinin var olup olmadığı da söylenmez).
    /// Admin/Personel: istenen müşteri; yoksa fiyat çözümünde 404.
    /// </summary>
    private async Task<int?> AuthorizedCustomerAsync(int? requested, CancellationToken ct)
    {
        switch (currentUser.Role)
        {
            case UserRole.Dealer:
                return currentUser.CustomerId ?? throw new ForbiddenException();

            case UserRole.SalesRep:
                if (requested is null)
                {
                    return null;
                }

                // Atanma kuralı CustomerAccess'te (D-036).
                return await customerAccess.CanSeeAsync(requested.Value, ct)
                    ? requested
                    : throw new ForbiddenException(ForeignCustomerMessage);

            case UserRole.Admin:
            case UserRole.Staff:
                return requested;

            default:
                throw new ForbiddenException();
        }
    }

    private async Task<IQueryable<Product>> FilterAsync(ProductListQuery query, CancellationToken ct)
    {
        var products = Visible();

        if (query.BrandId is { } brandId)
        {
            products = products.Where(p => p.BrandId == brandId);
        }

        if (query.CategoryId is { } categoryId)
        {
            var ids = await CategoryWithDescendantsAsync(categoryId, ct);
            products = products.Where(p => ids.Contains(p.CategoryId));
        }

        if (query.Search?.Trim() is { Length: > 0 } term)
        {
            products = search.Search(products, term);
        }

        var barcodes = SplitBarcodes(query.Barcodes);
        if (barcodes.Count > 0)
        {
            products = products.Where(p => barcodes.Contains(p.Barcode));
        }

        return products;
    }

    private IQueryable<Product> Visible() => db.Products.AsNoTracking().Where(p => p.IsActive);

    /// <summary>Kategori ağacı küçük: tamamı okunur, alt kategoriler bellekte bulunur (her derinlik).</summary>
    private async Task<List<int>> CategoryWithDescendantsAsync(int categoryId, CancellationToken ct)
    {
        var all = await db.Categories.AsNoTracking().Select(c => new { c.Id, c.ParentId }).ToListAsync(ct);
        var result = new List<int>();
        var pending = new Queue<int>();
        if (all.Exists(c => c.Id == categoryId))
        {
            pending.Enqueue(categoryId);
        }

        while (pending.TryDequeue(out var id))
        {
            if (result.Contains(id))
            {
                continue; // bozuk veride döngüye karşı
            }

            result.Add(id);
            foreach (var child in all.Where(c => c.ParentId == id))
            {
                pending.Enqueue(child.Id);
            }
        }

        return result;
    }

    private ProductDto ToDto(PricedProduct x)
    {
        var price = x.Resolve();
        var p = x.Product;
        return new ProductDto(
            p.Id,
            p.Barcode,
            p.Name,
            new NamedRef(p.BrandId, x.BrandName),
            new NamedRef(p.CategoryId, x.CategoryName),
            p.Unit,
            p.PackSize,
            p.VatRate,
            price.Price,
            price.Source,
            currentUser.Role == UserRole.Dealer ? null : p.BasePrice,
            images.ProductImage(p.ImageFileName));
    }
}
