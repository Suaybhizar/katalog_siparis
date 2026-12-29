namespace KatalogSiparis.Api.Images;

/// <summary>Ürün görselleri (D-031). Dosyalar repoda değil; klasör .gitignore'da.</summary>
public sealed class ImageOptions
{
    public const string SectionName = "Images";
    public const string RequestPath = "/images/products";

    /// <summary>Küçük görsellerin alt klasörü; aynı adres altında sunulur (/images/products/thumbs/{barkod}.webp).</summary>
    public const string ThumbnailFolder = "thumbs";

    /// <summary>Barkod başına tek görsel olduğundan küçük görselin adı barkoddur.</summary>
    public static string ThumbnailFileName(string fileName) => Path.ChangeExtension(fileName, ".webp");

    /// <summary>Görsel klasörü. Göreliyse uygulama kök klasörüne (content root) göre.</summary>
    public string RootPath { get; set; } = Path.Combine("storage", "images", "products");

    /// <summary>Görsel klasörünün tam yolu.</summary>
    public string GetRootDirectory(string contentRootPath) => Path.GetFullPath(RootPath, contentRootPath);

    /// <summary>
    /// Görsel adreslerinin başı, ör. https://api.ornek.com. Boşsa isteğin adresi kullanılır.
    /// Ters vekil (proxy) arkasında host başlığına güvenmemek için üretimde zorunludur (ProductionChecks).
    /// </summary>
    public string? PublicBaseUrl { get; set; }

    /// <summary>Yalnızca bu uzantılar sunulur; diğer her dosya 404.</summary>
    public static readonly IReadOnlyDictionary<string, string> ContentTypes = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
    {
        [".jpg"] = "image/jpeg",
        [".jpeg"] = "image/jpeg",
        [".png"] = "image/png",
        [".webp"] = "image/webp",
    };
}
