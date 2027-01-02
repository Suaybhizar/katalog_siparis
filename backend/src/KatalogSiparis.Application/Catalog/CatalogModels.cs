using System.Text.Json.Serialization;
using FluentValidation;
using KatalogSiparis.Application.Common.Json;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Pricing;

namespace KatalogSiparis.Application.Catalog;

/// <summary>GET /products sorgu parametreleri.</summary>
public sealed class ProductListQuery
{
    public int Page { get; init; } = 1;
    public int PageSize { get; init; } = Paging.DefaultPageSize;

    /// <summary>Ad, marka adı (Türkçe harf ve büyük/küçük harf duyarsız) veya barkod başı.</summary>
    public string? Search { get; init; }

    public int? BrandId { get; init; }

    /// <summary>Alt kategoriler dahil.</summary>
    public int? CategoryId { get; init; }

    /// <summary>name (varsayılan), priceAsc, priceDesc. Fiyat sıralaması çözülmüş (müşteriye göre) fiyatla yapılır.</summary>
    public string? Sort { get; init; }

    /// <summary>Fiyatların hangi müşteriye göre çözüleceği. Bayide yok sayılır; temsilci yalnızca kendi müşterisini verebilir.</summary>
    public int? CustomerId { get; init; }

    /// <summary>Virgülle ayrılmış barkodlar (en fazla 100); sepetteki ürünlerin fiyatını tek istekte yenilemek için.</summary>
    public string? Barcodes { get; init; }
}

public static class ProductSorts
{
    public const string Name = "name";
    public const string PriceAsc = "priceAsc";
    public const string PriceDesc = "priceDesc";

    public static readonly string[] All = [Name, PriceAsc, PriceDesc];
}

public sealed record NamedRef(int Id, string Name);

/// <summary>Katalog ürünü. Fiyatlar KDV hariç; tutarlar metin ("89.90", D-030).</summary>
/// <remarks>Id: yönetim uçları (liste fiyatı, özel fiyat) ürünü kimliğiyle alır.</remarks>
public sealed record ProductDto(
    int Id,
    string Barcode,
    string Name,
    NamedRef Brand,
    NamedRef Category,
    string Unit,
    int PackSize,
    decimal VatRate,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal Price,
    PriceSource PriceSource,
    // Bayiye gönderilmez: genel fiyatı ve dolayısıyla indirimini görmesin.
    [property: JsonConverter(typeof(NullableMoneyJsonConverter)), JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] decimal? BasePrice,
    string? ImageUrl,
    string? ThumbnailUrl);

public sealed record BrandDto(int Id, string Name, byte[] RowVersion);

public sealed record CategoryDto(int Id, string Name, int? ParentId, int SortOrder, byte[] RowVersion);

internal sealed class ProductListQueryValidator : AbstractValidator<ProductListQuery>
{
    public const int MaxSearchLength = 100;
    public const int MaxBarcodes = Paging.MaxPageSize;

    public ProductListQueryValidator()
    {
        RuleFor(q => q.Page).GreaterThanOrEqualTo(1).WithMessage("Sayfa numarası 1 veya daha büyük olmalıdır.")
            .LessThanOrEqualTo(Paging.MaxPage).WithMessage(Paging.MaxPageMessage);
        RuleFor(q => q.PageSize).InclusiveBetween(1, Paging.MaxPageSize)
            .WithMessage($"Sayfa boyutu 1 ile {Paging.MaxPageSize} arasında olmalıdır.");
        RuleFor(q => q.Search).MaximumLength(MaxSearchLength)
            .WithMessage($"Arama metni en fazla {MaxSearchLength} karakter olabilir.");
        RuleFor(q => q.BrandId).GreaterThan(0).When(q => q.BrandId is not null).WithMessage("Marka geçersiz.");
        RuleFor(q => q.CategoryId).GreaterThan(0).When(q => q.CategoryId is not null).WithMessage("Kategori geçersiz.");
        RuleFor(q => q.CustomerId).GreaterThan(0).When(q => q.CustomerId is not null).WithMessage("Müşteri geçersiz.");
        RuleFor(q => q.Sort)
            .Must(s => s is null || ProductSorts.All.Contains(s, StringComparer.Ordinal))
            .WithMessage($"Sıralama şunlardan biri olmalıdır: {string.Join(", ", ProductSorts.All)}.");
        RuleFor(q => q.Barcodes)
            .Must(b => CatalogQueryService.SplitBarcodes(b).Count <= MaxBarcodes)
            .WithMessage($"En fazla {MaxBarcodes} barkod verilebilir.")
            .Must(b => CatalogQueryService.SplitBarcodes(b).All(x => x.Length <= 32 && x.All(char.IsAsciiDigit)))
            .WithMessage("Barkodlar yalnızca rakamlardan oluşmalıdır.");
    }
}
