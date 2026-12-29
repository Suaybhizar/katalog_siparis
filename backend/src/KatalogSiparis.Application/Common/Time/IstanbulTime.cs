namespace KatalogSiparis.Application.Common.Time;

/// <summary>
/// Europe/Istanbul takvim günleri. Veritabanında UTC, raporlarda gün Istanbul'a göre (CLAUDE.md §4).
/// Saat dilimi kuralı işletim sisteminden (IANA kimliği; Windows'ta ICU ile de çalışır) okunur.
/// </summary>
public static class IstanbulTime
{
    public static readonly TimeZoneInfo Zone = TimeZoneInfo.FindSystemTimeZoneById("Europe/Istanbul");

    public static DateTime ToLocal(DateTime utc) =>
        TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), Zone);

    /// <summary>UTC anın Istanbul'daki takvim günü.</summary>
    public static DateOnly DateOf(DateTime utc) => DateOnly.FromDateTime(ToLocal(utc));

    /// <summary>Istanbul'da <paramref name="day"/> gününün başlangıcı (00:00), UTC olarak.</summary>
    public static DateTime DayStartUtc(DateOnly day) =>
        TimeZoneInfo.ConvertTimeToUtc(day.ToDateTime(TimeOnly.MinValue, DateTimeKind.Unspecified), Zone);
}
