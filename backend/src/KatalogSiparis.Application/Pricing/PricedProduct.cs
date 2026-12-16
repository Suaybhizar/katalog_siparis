using System.Linq.Expressions;
using KatalogSiparis.Domain.Entities;

namespace KatalogSiparis.Application.Pricing;

/// <summary>Ürün ve fiyat adayları. Adaylar SQL'de ilişkili alt sorgularla tek seferde gelir (N+1 yok).</summary>
public sealed class PricedProduct
{
    public required Product Product { get; init; }
    public required string BrandName { get; init; }
    public required string CategoryName { get; init; }
    public decimal? Special { get; init; }
    public decimal? CustomerList { get; init; }
    public decimal? DefaultList { get; init; }

    public ResolvedPrice Resolve() => PricePriority.Pick(Special, CustomerList, DefaultList, Product.BasePrice);

    /// <summary>Sıralama için SQL'e çevrilen fiyat: COALESCE(özel, müşteri listesi, varsayılan, temel). <see cref="PricePriority.Pick"/> ile aynı sıra.</summary>
    public static readonly Expression<Func<PricedProduct, decimal>> EffectivePrice =
        x => x.Special ?? x.CustomerList ?? x.DefaultList ?? x.Product.BasePrice;
}
