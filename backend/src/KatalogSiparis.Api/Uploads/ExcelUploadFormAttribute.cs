using KatalogSiparis.Application.DataImport;

namespace KatalogSiparis.Api.Uploads;

/// <summary>Excel yükleme formu (<see cref="UploadFormAttribute"/>).</summary>
public sealed class ExcelUploadFormAttribute()
    : UploadFormAttribute(ExcelUpload.MaxFileBytes, ExcelUpload.RequiredMessage, ExcelUpload.TooLargeMessage)
{
    /// <summary>Dosya sınırı + multipart başlıkları için pay.</summary>
    public const int MaxRequestBytes = 6 * 1024 * 1024;
}
