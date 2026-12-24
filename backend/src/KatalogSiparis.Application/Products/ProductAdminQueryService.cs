using FluentValidation;
using KatalogSiparis.Application.Catalog;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Products;

/// <summary>Yönetim ekranı için ürün okuma (yetki API'de: yalnızca admin). Silinmiş ürünler global filtreyle hariç.</summary>
public sealed class ProductAdminQueryService(
    IAppDbContext db,
    IProductSearch search,
    IImageUrlBuilder images,
    IValidator<AdminProductListQuery> validator)
{
    public async Task<PagedResult<AdminProductDto>> ListAsync(AdminProductListQuery query, CancellationToken ct)
    {
        await RegistrationSupport.ValidateAsync(validator, query, ct);

        var products = db.Products.AsNoTracking();

        if (query.IsActive is { } isActive)
        {
            products = products.Where(p => p.IsActive == isActive);
        }

        if (query.BrandId is { } brandId)
        {
            products = products.Where(p => p.BrandId == brandId);
        }

        if (query.CategoryId is { } categoryId)
        {
            var ids = await CategoryTree.WithDescendantsAsync(db, categoryId, ct);
            products = products.Where(p => ids.Contains(p.CategoryId));
        }

        if (query.Search?.Trim() is { Length: > 0 } term)
        {
            products = search.Search(products, term);
        }

        var total = await products.CountAsync(ct);
        var page = await WithNames(products
                .OrderBy(p => p.Name).ThenBy(p => p.Id)
                .Skip((query.Page - 1) * query.PageSize)
                .Take(query.PageSize))
            .ToListAsync(ct);

        return new PagedResult<AdminProductDto>(page.ConvertAll(ToDto), query.Page, query.PageSize, total);
    }

    public async Task<AdminProductDto> GetAsync(int id, CancellationToken ct)
    {
        var row = await WithNames(db.Products.AsNoTracking().Where(p => p.Id == id)).SingleOrDefaultAsync(ct)
            ?? throw new NotFoundException(ProductAdminService.NotFoundMessage);
        return ToDto(row);
    }

    private static IQueryable<Row> WithNames(IQueryable<Product> products) =>
        products.Select(p => new Row(p, p.Brand!.Name, p.Category!.Name));

    private AdminProductDto ToDto(Row row)
    {
        var p = row.Product;
        return new AdminProductDto(
            p.Id,
            p.Barcode,
            p.Name,
            new NamedRef(p.BrandId, row.BrandName),
            new NamedRef(p.CategoryId, row.CategoryName),
            p.Unit,
            p.PackSize,
            p.VatRate,
            p.BasePrice,
            p.IsActive,
            images.ProductImage(p.ImageFileName),
            images.ProductThumbnail(p.ImageFileName),
            p.RowVersion);
    }

    private sealed record Row(Product Product, string BrandName, string CategoryName);
}
