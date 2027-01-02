using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Application.Common.Time;

namespace KatalogSiparis.Application.Reports;

/// <summary>Istanbul günleriyle tarih aralığı, iki uç dahil. Raporlar ve sipariş indirme aynı kuralı kullanır.</summary>
internal readonly record struct ReportRange(DateOnly From, DateOnly To)
{
    // Takvimin uçlarında saat dilimi çevirisi taşar.
    private static readonly DateOnly Earliest = new(1900, 1, 1);
    private static readonly DateOnly Latest = new(9000, 12, 31);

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
        if (from < Earliest || from > Latest)
        {
            throw RegistrationSupport.Invalid("from", "Başlangıç tarihi 1900 ile 9000 yılları arasında olmalıdır.");
        }
        if (to < Earliest || to > Latest)
        {
            throw RegistrationSupport.Invalid("to", "Bitiş tarihi 1900 ile 9000 yılları arasında olmalıdır.");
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
