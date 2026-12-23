using System.Text.Json.Serialization;
using KatalogSiparis.Application.Common.Json;
using KatalogSiparis.Application.Common.Time;

namespace KatalogSiparis.Application.Reports;

/// <summary>
/// Sipariş özeti: tarih aralığında (iki uç dahil, Istanbul günü) günlere göre sipariş sayısı ve KDV dahil toplam.
/// Yalnızca siparişi olan günler listelenir, eskiden yeniye. Tutarlar metin (D-030).
/// </summary>
public sealed record OrderSummaryReportDto(
    DateOnly From,
    DateOnly To,
    IReadOnlyList<DailyOrderTotalDto> Days,
    int TotalOrderCount,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal TotalGrandTotal);

public sealed record DailyOrderTotalDto(
    DateOnly Date,
    int OrderCount,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal GrandTotal);

/// <summary>Bir siparişin rapora giren alanları: oluşturulma anı (UTC) ve KDV dahil toplam.</summary>
public readonly record struct OrderSummaryRow(DateTime CreatedAtUtc, decimal GrandTotal);

public static class OrderSummaryReport
{
    /// <summary>Seçilebilecek en uzun aralık (gün, iki uç dahil).</summary>
    public const int MaxDays = 366;

    /// <summary>Satırları Istanbul gününe göre gruplar; aralık dışındaki satırlar atılır.</summary>
    public static OrderSummaryReportDto Build(DateOnly from, DateOnly to, IEnumerable<OrderSummaryRow> rows)
    {
        var days = rows
            .Select(r => (Date: IstanbulTime.DateOf(r.CreatedAtUtc), r.GrandTotal))
            .Where(r => r.Date >= from && r.Date <= to)
            .GroupBy(r => r.Date)
            .OrderBy(g => g.Key)
            .Select(g => new DailyOrderTotalDto(g.Key, g.Count(), g.Sum(r => r.GrandTotal)))
            .ToList();
        return new OrderSummaryReportDto(from, to, days, days.Sum(d => d.OrderCount), days.Sum(d => d.GrandTotal));
    }
}
