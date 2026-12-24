using KatalogSiparis.Application.Catalog;
using KatalogSiparis.Application.Products;
using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.Application.DataImport;

/// <summary>Excel sütunu. <paramref name="Aliases"/> kabul edilen diğer başlıklar, <paramref name="Rule"/> şablonda görünen açıklama.</summary>
internal sealed record ImportColumn(string Header, string Rule, params string[] Aliases)
{
    public bool Matches(string header)
    {
        var key = CatalogNames.Key(header);
        return key == CatalogNames.Key(Header) || Aliases.Any(a => CatalogNames.Key(a) == key);
    }
}

/// <summary>Şablon, okuma ve hata raporu aynı sütun tanımını kullanır; başlık değişirse üçü birden değişir.</summary>
internal static class ImportColumns
{
    public static readonly ImportColumn Barcode = new(
        "Barkod", "Yalnızca rakam. 13 haneliyse kontrol hanesi doğru olmalı. Aynı barkod dosyada bir kez geçebilir.");
    public static readonly ImportColumn Name = new("Ürün Adı", "En fazla 200 karakter.");
    public static readonly ImportColumn Brand = new("Marka", "Uygulamada kayıtlı bir marka adı.");
    public static readonly ImportColumn Category = new(
        "Kategori", "Uygulamada kayıtlı bir kategori adı. Aynı ad birden çok yerdeyse \"Üst > Alt\" biçiminde yazın.");
    public static readonly ImportColumn Unit = new("Birim", "Ör. Adet, Kutu. En fazla 20 karakter.");
    public static readonly ImportColumn PackSize = new("Koli İçi Adet", "En az 1, tam sayı.");
    public static readonly ImportColumn VatRate = new("KDV Oranı", "0 ile 100 arasında tam sayı, ör. 20.");
    public static readonly ImportColumn Price = new(
        "Fiyat (KDV hariç)", "Birim fiyat, ör. 1.234,56 veya 89,90. En fazla 2 ondalık hane.", "Fiyat");

    public static readonly IReadOnlyList<ImportColumn> Product = [Barcode, Name, Brand, Category, Unit, PackSize, VatRate, Price];
    public static readonly IReadOnlyList<ImportColumn> ListPrice = [Barcode, Price];

    public static IReadOnlyList<ImportColumn> For(ImportJobType type) => type switch
    {
        ImportJobType.Product => Product,
        ImportJobType.Price => ListPrice,
        _ => throw new ArgumentOutOfRangeException(nameof(type)),
    };

    /// <summary>
    /// Her beklenen sütunun dosyadaki yeri. Sıra önemsizdir, fazla sütunlar yok sayılır. Eksik veya iki kez geçen
    /// başlıkta dosyanın tamamı reddedilir (400).
    /// </summary>
    public static IReadOnlyList<int> Locate(IReadOnlyList<ImportColumn> columns, IReadOnlyList<string> headers)
    {
        var missing = new List<string>();
        var positions = new List<int>();
        foreach (var column in columns)
        {
            var found = Enumerable.Range(0, headers.Count).Where(i => column.Matches(headers[i])).ToList();
            if (found.Count > 1)
            {
                throw ExcelUpload.Invalid($"\"{column.Header}\" sütunu dosyada birden çok kez var.");
            }
            if (found.Count == 0)
            {
                missing.Add(column.Header);
                continue;
            }
            positions.Add(found[0]);
        }
        return missing.Count == 0
            ? positions
            : throw ExcelUpload.Invalid($"Dosyada şu sütunlar eksik: {string.Join(", ", missing)}. Şablonu indirip kullanın.");
    }

    /// <summary>Doğrulayıcının alan adından Excel sütunu; bilinmiyorsa null (hata satırın geneline yazılır).</summary>
    public static ImportColumn? OfProperty(string property) => property switch
    {
        nameof(ProductInput.Barcode) => Barcode,
        nameof(ProductInput.Name) => Name,
        nameof(ProductInput.BrandId) => Brand,
        nameof(ProductInput.CategoryId) => Category,
        nameof(ProductInput.Unit) => Unit,
        nameof(ProductInput.PackSize) => PackSize,
        nameof(ProductInput.VatRate) => VatRate,
        nameof(ProductInput.BasePrice) or nameof(Pricing.PriceListItemInput.Price) => Price,
        _ => null,
    };
}
