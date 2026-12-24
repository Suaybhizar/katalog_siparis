namespace KatalogSiparis.Application.Common.Interfaces;

/// <summary>Ürün görseli dosyaları (D-041). Uygulama katmanı klasörün yerini bilmez.</summary>
public interface IProductImageStore
{
    /// <summary>İçeriği sunulmayan, rastgele adlı geçici dosyaya yazar ve adını döner. Yazma yarıda kalırsa dosyayı siler.</summary>
    Task<string> SaveTemporaryAsync(Stream content, CancellationToken cancellationToken = default);

    /// <summary>Geçici dosyayı kalıcı adına taşır; aynı adlı eski görselin üzerine yazar.</summary>
    Task PublishAsync(string temporaryName, string fileName);

    /// <summary>Geçici dosyayı siler; dosya yoksa (taşındıysa) bir şey yapmaz.</summary>
    Task DeleteTemporaryAsync(string temporaryName);

    /// <summary>Aynı barkodun <paramref name="fileName"/> dışındaki uzantılı görsellerini siler.</summary>
    Task DeleteOtherFormatsAsync(string fileName);

    /// <summary>
    /// Yayınlanmış görselin küçük kopyasını yazar; içerik null ise eskisini siler. Dosya hatası yüklemeyi bozmaz, loglanır.
    /// </summary>
    Task ReplaceThumbnailAsync(string fileName, byte[]? content);
}
