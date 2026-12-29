using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Application.Common.Time;

namespace KatalogSiparis.Application.Reports;

/// <summary>Istanbul günleriyle tarih aralığı, iki uç dahil. Raporlar ve sipariş indirme aynı kuralı kullanır.</summary>
internal readonly record struct ReportRange(DateOnly From, DateOnly To)
{
    public DateTime StartUtc => IstanbulTime.DayStartUtc(From);

    /// <summary>Hariç.</summary>
    public DateTime EndUtc => IstanbulTime.DayStartUtc(To.AddDays(1));

    public static ReportRange Validate(DateOnly? from, DateOnly? to)
    {
        if (from is null)
        {
            throw RegistrationSupport.Invalid("from", "Başlangıç tarihi gerekli.");
        }
        if (to is null)
        {
            throw RegistrationSupport.Invalid("to", "Bitiş tarihi gerekli.");
        }
        if (to < from)
        {
            throw RegistrationSupport.Invalid("to", "Bitiş tarihi başlangıçtan önce olamaz.");
        }
        if (to.Value.DayNumber - from.Value.DayNumber + 1 > OrderSummaryReport.MaxDays)
        {
            throw RegistrationSupport.Invalid("to", $"Tarih aralığı en fazla {OrderSummaryReport.MaxDays} gün olabilir.");
        }
        return new ReportRange(from.Value, to.Value);
    }
}
