namespace KatalogSiparis.Application.Common.Interfaces;

/// <summary>Görsel dosya adından istemcinin açabileceği mutlak adresi üretir (D-031). Uygulama katmanı host bilgisini bilmez.</summary>
public interface IImageUrlBuilder
{
    string? ProductImage(string? fileName);
}
