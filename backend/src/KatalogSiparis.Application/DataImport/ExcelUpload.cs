using FluentValidation;
using KatalogSiparis.Application.Common.Registration;

namespace KatalogSiparis.Application.DataImport;

/// <summary>Yüklenen Excel. <paramref name="FileName"/> yalnızca geçmişte gösterilir; yol olarak kullanılmaz, loglanmaz.</summary>
public sealed record ExcelUpload(Stream Content, long Length, string FileName, string? ContentType)
{
    /// <summary>5 MB; tam sınır geçerlidir.</summary>
    public const long MaxFileBytes = 5 * 1024 * 1024;

    public const string ExcelContentType = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
    public const int MaxFileNameLength = 260;

    public const string RequiredMessage = "Excel dosyası seçilmelidir.";
    public const string TooLargeMessage = "Excel dosyası en fazla 5 MB olabilir.";
    public const string UnsupportedMessage = "Yalnızca .xlsx biçimindeki Excel dosyası yüklenebilir.";

    /// <summary>Boyut, uzantı, içerik türü ve zip imzası. Akış başa sarılır.</summary>
    public static async Task<ExcelUpload> ValidateAsync(ExcelUpload? upload, CancellationToken cancellationToken = default)
    {
        if (upload is null || upload.Length == 0)
        {
            throw Invalid(RequiredMessage);
        }
        if (upload.Length > MaxFileBytes)
        {
            throw Invalid(TooLargeMessage);
        }

        var header = new byte[4];
        var read = await upload.Content.ReadAtLeastAsync(header, header.Length, throwOnEndOfStream: false, cancellationToken);
        upload.Content.Position = 0;

        var mediaType = upload.ContentType?.Split(';')[0].Trim();
        if (!CleanFileName(upload.FileName).EndsWith(".xlsx", StringComparison.OrdinalIgnoreCase)
            || !string.Equals(mediaType, ExcelContentType, StringComparison.OrdinalIgnoreCase)
            || !header.AsSpan(0, read).SequenceEqual("PK\u0003\u0004"u8))
        {
            throw Invalid(UnsupportedMessage);
        }
        return upload;
    }

    /// <summary>Klasör bölümünü (Windows ve Unix ayracı) ve denetim karakterlerini atar, uzunluğu sınırlar.</summary>
    public static string CleanFileName(string? fileName)
    {
        var name = fileName ?? "";
        name = name[(name.LastIndexOfAny(['/', '\\']) + 1)..];
        name = string.Concat(name.Where(c => !char.IsControl(c))).Trim();
        // Uzun adda uzantı korunsun diye baştan kesilir.
        return name.Length <= MaxFileNameLength ? name : name[^MaxFileNameLength..];
    }

    public static ValidationException Invalid(string message) => RegistrationSupport.Invalid("file", message);
}
