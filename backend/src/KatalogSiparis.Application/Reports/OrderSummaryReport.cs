using System.Text.Json.Serialization;
using KatalogSiparis.Application.Common.Json;
using KatalogSiparis.Application.Common.Time;
using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.Application.Reports;

/// <summary>
/// Sipariş özeti: tarih aralığında (iki uç dahil, Istanbul günü) günlere göre sipariş sayısı ve KDV dahil toplam.
/// Yalnızca siparişi olan günler listelenir, eskiden yeniye. Tutarlar metin (D-030).
/// Günler ve toplamlar iptalleri içermez; <see cref="ByStatus"/> iptaller dahil, siparişi olan durumları akış
/// sırasıyla verir (D-045). <see cref="Months"/> aynı günlerin aylık toplamıdır; aralık ay ortasında başlarsa
/// o ayın yalnızca aralıktaki günleri sayılır.
/// </summary>
public sealed record OrderSummaryReportDto(
    DateOnly From,
    DateOnly To,
    IReadOnlyList<DailyOrderTotalDto> Days,
    int TotalOrderCount,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal TotalGrandTotal,
    IReadOnlyList<StatusOrderTotalDto> ByStatus,
    IReadOnlyList<MonthlyOrderTotalDto> Months);

public sealed record StatusOrderTotalDto(
    OrderStatus Status,
    int OrderCount,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal GrandTotal);

public sealed record DailyOrderTotalDto(
    DateOnly Date,
    int OrderCount,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal GrandTotal);

/// <param name="Month">Ayın ilk günü.</param>
public sealed record MonthlyOrderTotalDto(
    DateOnly Month,
    int OrderCount,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal GrandTotal);

/// <summary>Bir siparişin rapora giren alanları: oluşturulma anı (UTC), KDV dahil toplam ve durum.</summary>
public readonly record struct OrderSummaryRow(DateTime CreatedAtUtc, decimal GrandTotal, OrderStatus Status);

public static class OrderSummaryReport
{
    /// <summary>Seçilebilecek en uzun aralık (gün, iki uç dahil).</summary>
    public const int MaxDays = 366;

    /// <summary>Satırları Istanbul gününe göre gruplar; aralık dışındaki satırlar atılır.</summary>
    public static OrderSummaryReportDto Build(DateOnly from, DateOnly to, IEnumerable<OrderSummaryRow> rows)
    {
        var inRange = rows
            .Select(r => (Date: IstanbulTime.DateOf(r.CreatedAtUtc), r.GrandTotal, r.Status))
            .Where(r => r.Date >= from && r.Date <= to)
            .ToList();
        var days = inRange
            .Where(r => r.Status != OrderStatus.Cancelled)
            .GroupBy(r => r.Date)
            .OrderBy(g => g.Key)
            .Select(g => new DailyOrderTotalDto(g.Key, g.Count(), g.Sum(r => r.GrandTotal)))
            .ToList();
        var months = days
            .GroupBy(d => new DateOnly(d.Date.Year, d.Date.Month, 1))
            .Select(g => new MonthlyOrderTotalDto(g.Key, g.Sum(d => d.OrderCount), g.Sum(d => d.GrandTotal)))
            .ToList();
        var byStatus = inRange
            .GroupBy(r => r.Status)
            .OrderBy(g => g.Key)
            .Select(g => new StatusOrderTotalDto(g.Key, g.Count(), g.Sum(r => r.GrandTotal)))
            .ToList();
        return new OrderSummaryReportDto(
            from, to, days, days.Sum(d => d.OrderCount), days.Sum(d => d.GrandTotal), byStatus, months);
    }
}
