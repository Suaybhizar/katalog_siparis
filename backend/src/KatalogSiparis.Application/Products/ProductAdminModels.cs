using System.Text.Json.Serialization;
using FluentValidation;
using KatalogSiparis.Application.Catalog;
using KatalogSiparis.Application.Common.Json;
using KatalogSiparis.Application.Common.Paging;

namespace KatalogSiparis.Application.Products;

/// <summary>Yönetim ekranının ürünü. Fiyat KDV hariç genel fiyattır ve metin olarak gider (D-030).</summary>
public sealed record AdminProductDto(
    int Id,
    string Barcode,
    string Name,
    NamedRef Brand,
    NamedRef Category,
    string Unit,
    int PackSize,
    decimal VatRate,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal BasePrice,
    bool IsActive,
    string? ImageUrl,
    string? ThumbnailUrl,
    byte[] RowVersion);

/// <summary>GET /admin/products sorgu parametreleri. Pasif ürünler dahildir.</summary>
public sealed class AdminProductListQuery
{
    public int Page { get; init; } = 1;
    public int PageSize { get; init; } = Paging.DefaultPageSize;

    /// <summary>Ad, marka adı (Türkçe harf ve büyük/küçük harf duyarsız) veya barkod başı.</summary>
    public string? Search { get; init; }

    public int? BrandId { get; init; }

    /// <summary>Alt kategoriler dahil.</summary>
    public int? CategoryId { get; init; }

    /// <summary>Boşsa aktif ve pasif birlikte.</summary>
    public bool? IsActive { get; init; }
}

internal sealed class AdminProductListQueryValidator : AbstractValidator<AdminProductListQuery>
{
    public AdminProductListQueryValidator()
    {
        RuleFor(q => q.Page).GreaterThanOrEqualTo(1).WithMessage("Sayfa numarası 1 veya daha büyük olmalıdır.")
            .LessThanOrEqualTo(Paging.MaxPage).WithMessage(Paging.MaxPageMessage);
        RuleFor(q => q.PageSize).InclusiveBetween(1, Paging.MaxPageSize)
            .WithMessage($"Sayfa boyutu 1 ile {Paging.MaxPageSize} arasında olmalıdır.");
        RuleFor(q => q.Search).MaximumLength(ProductListQueryValidator.MaxSearchLength)
            .WithMessage($"Arama metni en fazla {ProductListQueryValidator.MaxSearchLength} karakter olabilir.");
        RuleFor(q => q.BrandId).GreaterThan(0).When(q => q.BrandId is not null).WithMessage("Marka geçersiz.");
        RuleFor(q => q.CategoryId).GreaterThan(0).When(q => q.CategoryId is not null).WithMessage("Kategori geçersiz.");
    }
}
