using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Errors;

/// <summary>
/// Çerçevenin ürettiği (gövdesiz 401/403/404/429) yanıtların İngilizce başlıklarını Türkçeye çevirir.
/// Kodun kendisinin verdiği başlıklara (ör. "E-posta veya şifre hatalı.") dokunmaz.
/// </summary>
internal static class ProblemTitles
{
    private static readonly Dictionary<int, (string Default, string Turkish)> Titles = new()
    {
        [StatusCodes.Status400BadRequest] = ("One or more validation errors occurred.", "Gönderilen bilgiler geçersiz."),
        [StatusCodes.Status401Unauthorized] = ("Unauthorized", "Oturum açmanız gerekiyor."),
        [StatusCodes.Status403Forbidden] = ("Forbidden", "Bu işlem için yetkiniz yok."),
        [StatusCodes.Status404NotFound] = ("Not Found", "Kayıt bulunamadı."),
        [StatusCodes.Status415UnsupportedMediaType] = ("Unsupported Media Type", "İstek biçimi desteklenmiyor."),
        [StatusCodes.Status429TooManyRequests] = ("Too Many Requests", "Çok fazla deneme yapıldı. Lütfen biraz sonra tekrar deneyin."),
    };

    public static void Translate(ProblemDetails problem)
    {
        if (problem.Status is { } status
            && Titles.TryGetValue(status, out var title)
            && (problem.Title is null || problem.Title == title.Default))
        {
            problem.Title = title.Turkish;
        }
    }
}
