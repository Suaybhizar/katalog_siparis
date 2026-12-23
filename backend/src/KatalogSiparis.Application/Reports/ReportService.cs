using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Application.Common.Time;
using KatalogSiparis.Application.Orders;
using KatalogSiparis.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Reports;

/// <summary>
/// Yönetim raporları. Yetki (Admin, Personel) controller politikasında; sorgu yine de sipariş görünürlüğüyle
/// (OrderAccess) daraltılır. İptal edilen siparişler rapora girmez; gün, siparişin oluşturulduğu Istanbul günüdür.
/// </summary>
public sealed class ReportService(IAppDbContext db, ICurrentUser currentUser)
{
    public async Task<OrderSummaryReportDto> GetOrderSummaryAsync(
        DateOnly? from, DateOnly? to, CancellationToken cancellationToken = default)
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

        var startUtc = IstanbulTime.DayStartUtc(from.Value);
        var endUtc = IstanbulTime.DayStartUtc(to.Value.AddDays(1));

        // Gün gruplaması bellekte (saat dilimi kuralı SQL'e taşınmaz); yalnızca iki sütun okunur, aralık sınırlı.
        var rows = await OrderAccess.Scope(db.Orders.AsNoTracking(), db, currentUser)
            .Where(o => o.Status != OrderStatus.Cancelled && o.CreatedAt >= startUtc && o.CreatedAt < endUtc)
            .Select(o => new OrderSummaryRow(o.CreatedAt, o.GrandTotal))
            .ToListAsync(cancellationToken);

        return OrderSummaryReport.Build(from.Value, to.Value, rows);
    }
}
