using KatalogSiparis.Application.Common.Interfaces;
using Microsoft.Extensions.Options;

namespace KatalogSiparis.Api.Images;

/// <summary>Ürün görsellerinin dosya sistemi uygulaması (D-041). Geçici dosyalar aynı klasörde .tmp uzantılıdır; sunulmaz.</summary>
public sealed class ProductImageStore(
    IOptions<ImageOptions> options, IHostEnvironment environment, ILogger<ProductImageStore> logger) : IProductImageStore
{
    private const string TemporaryExtension = ".tmp";

    // Windows'ta o an okunan dosyanın üzerine yazılamaz ve dosya silinemez; okuma genellikle milisaniyeler sürer.
    private static readonly TimeSpan[] RetryDelays =
        [TimeSpan.FromMilliseconds(50), TimeSpan.FromMilliseconds(100), TimeSpan.FromMilliseconds(200), TimeSpan.FromMilliseconds(400)];

    private readonly string _root = options.Value.GetRootDirectory(environment.ContentRootPath);

    public async Task<string> SaveTemporaryAsync(Stream content, CancellationToken cancellationToken = default)
    {
        Directory.CreateDirectory(_root);
        var name = Guid.NewGuid().ToString("N") + TemporaryExtension;
        try
        {
            await using var file = new FileStream(PathOf(name), FileMode.CreateNew, FileAccess.Write, FileShare.None);
            await content.CopyToAsync(file, cancellationToken);
        }
        catch
        {
            await DeleteTemporaryAsync(name);
            throw;
        }
        return name;
    }

    public Task PublishAsync(string temporaryName, string fileName) =>
        WithRetryAsync(() =>
        {
            EnsureNewerThanTarget(PathOf(temporaryName), PathOf(fileName));
            File.Move(PathOf(temporaryName), PathOf(fileName), overwrite: true);
        });

    /// <summary>
    /// Görsel adresinin sürümü değişme zamanıdır (D-041). Dosya saati adım adım ilerlediği (veya geri alınabildiği) için
    /// art arda yüklemeler aynı zamanı alabilir; yeni dosya eskisinden her zaman daha yeni görünmeli.
    /// </summary>
    private static void EnsureNewerThanTarget(string source, string target)
    {
        if (!File.Exists(target))
        {
            return;
        }
        var previous = File.GetLastWriteTimeUtc(target);
        if (File.GetLastWriteTimeUtc(source) <= previous)
        {
            File.SetLastWriteTimeUtc(source, previous.AddMilliseconds(1));
        }
    }

    public Task DeleteTemporaryAsync(string temporaryName) => TryDeleteAsync(temporaryName);

    public async Task DeleteOtherFormatsAsync(string fileName)
    {
        foreach (var extension in ImageOptions.ContentTypes.Keys)
        {
            var other = Path.ChangeExtension(fileName, extension);
            if (other != fileName)
            {
                await TryDeleteAsync(other);
            }
        }
    }

    public async Task ReplaceThumbnailAsync(string fileName, byte[]? content)
    {
        var name = Path.Combine(ImageOptions.ThumbnailFolder, ImageOptions.ThumbnailFileName(fileName));
        if (content is null)
        {
            await TryDeleteAsync(name);
            return;
        }

        var temporaryName = Path.Combine(ImageOptions.ThumbnailFolder, Guid.NewGuid().ToString("N") + TemporaryExtension);
        try
        {
            Directory.CreateDirectory(PathOf(ImageOptions.ThumbnailFolder));
            await File.WriteAllBytesAsync(PathOf(temporaryName), content);
            // Aynı değişme zamanı "bu görselin kopyası" demektir; ImageUrlBuilder eski kopyayı böyle ayırır.
            File.SetLastWriteTimeUtc(PathOf(temporaryName), File.GetLastWriteTimeUtc(PathOf(fileName)));
            await WithRetryAsync(() => File.Move(PathOf(temporaryName), PathOf(name), overwrite: true));
        }
        catch (Exception ex) when (IsFileBusy(ex))
        {
            logger.LogWarning(ex, "Küçük görsel yazılamadı: {FileName}", fileName);
            await TryDeleteAsync(temporaryName);
        }
    }

    /// <summary>Temizlik hatası, sonucu belli olmuş isteği bozmaz; artık dosya loglanır, sonraki yükleme yeniden dener.</summary>
    private async Task TryDeleteAsync(string name)
    {
        try
        {
            await WithRetryAsync(() => File.Delete(PathOf(name)));
        }
        catch (Exception ex) when (IsFileBusy(ex))
        {
            logger.LogWarning(ex, "Görsel klasöründeki dosya silinemedi: {FileName}", name);
        }
    }

    private static async Task WithRetryAsync(Action action)
    {
        for (var attempt = 0; ; attempt++)
        {
            try
            {
                action();
                return;
            }
            catch (Exception ex) when (IsFileBusy(ex) && attempt < RetryDelays.Length)
            {
                await Task.Delay(RetryDelays[attempt]);
            }
        }
    }

    // Açık dosyanın üzerine taşıma Windows'ta "erişim engellendi" (UnauthorizedAccessException) da verebilir.
    private static bool IsFileBusy(Exception ex) => ex is IOException or UnauthorizedAccessException;

    private string PathOf(string name) => Path.Combine(_root, name);
}
