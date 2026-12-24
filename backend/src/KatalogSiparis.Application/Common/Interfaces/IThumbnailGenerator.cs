namespace KatalogSiparis.Application.Common.Interfaces;

/// <summary>Ürün görselinden listeler için küçük boyutlu kopya üretir.</summary>
public interface IThumbnailGenerator
{
    /// <summary>WebP içerik. Görsel çözülemiyorsa veya çok büyükse null; hata fırlatmaz (yükleme bundan etkilenmez).</summary>
    byte[]? Create(byte[] image);
}
