using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Infrastructure.Persistence;

/// <summary>
/// D-034. Arama Latin1_General_100_CI_AI ile yapılır: "sampuan" → "Şampuan", "ISIK" → "ışık", "IZMIR" → "İzmir".
/// Turkish_100_CI_AI bunları bulmaz (Ş, Ö, Ç, Ğ, Ü'yü ayrı harf sayar). Sıralama ise Turkish_100_CI_AI ile:
/// Products.Name sütununun harmanlaması budur (Ç, C'den sonra; I, İ'den önce). Flutter'daki normalizeForSearch ile aynı davranış.
/// </summary>
internal sealed class SqlServerProductSearch : IProductSearch
{
    public const string SearchCollation = "Latin1_General_100_CI_AI";
    public const string SortCollation = "Turkish_100_CI_AI";
    private const string Escape = "\\";

    public IQueryable<Product> Search(IQueryable<Product> products, string term)
    {
        var pattern = "%" + EscapeLike(term) + "%";
        var isBarcodePrefix = term.All(char.IsAsciiDigit);

        return products.Where(p =>
            EF.Functions.Like(EF.Functions.Collate(p.Name, SearchCollation), pattern, Escape)
            || EF.Functions.Like(EF.Functions.Collate(p.Brand!.Name, SearchCollation), pattern, Escape)
            || (isBarcodePrefix && p.Barcode.StartsWith(term)));
    }

    public IQueryable<Brand> OrderBrandsByName(IQueryable<Brand> brands) =>
        brands.OrderBy(b => EF.Functions.Collate(b.Name, SortCollation)).ThenBy(b => b.Id);

    internal static string EscapeLike(string value) =>
        value.Replace(Escape, Escape + Escape, StringComparison.Ordinal)
            .Replace("%", Escape + "%", StringComparison.Ordinal)
            .Replace("_", Escape + "_", StringComparison.Ordinal)
            .Replace("[", Escape + "[", StringComparison.Ordinal);
}
