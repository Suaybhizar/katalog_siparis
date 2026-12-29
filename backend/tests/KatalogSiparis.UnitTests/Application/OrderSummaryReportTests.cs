using KatalogSiparis.Application.Common.Time;
using KatalogSiparis.Application.Reports;
using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.UnitTests.Application;

public sealed class OrderSummaryReportTests
{
    private static OrderSummaryRow Row(int year, int month, int day, int hour, int minute, decimal total,
        OrderStatus status = OrderStatus.Submitted) =>
        new(new DateTime(year, month, day, hour, minute, 0, DateTimeKind.Utc), total, status);

    [Fact]
    public void Istanbul_day_starts_at_21_utc_of_previous_day()
    {
        IstanbulTime.DayStartUtc(new DateOnly(2026, 12, 23))
            .Should().Be(new DateTime(2026, 12, 22, 21, 0, 0, DateTimeKind.Utc));
        IstanbulTime.DateOf(new DateTime(2026, 12, 22, 20, 59, 59, DateTimeKind.Utc)).Should().Be(new DateOnly(2026, 12, 22));
        IstanbulTime.DateOf(new DateTime(2026, 12, 22, 21, 0, 0, DateTimeKind.Utc)).Should().Be(new DateOnly(2026, 12, 23));
    }

    [Fact]
    public void Groups_by_istanbul_day_sorted_with_totals()
    {
        var rows = new[]
        {
            Row(2026, 12, 22, 21, 30, 100.10m), // Istanbul 23.12 00:30
            Row(2026, 12, 22, 20, 30, 50.00m),  // Istanbul 22.12 23:30
            Row(2026, 12, 23, 10, 0, 0.05m),    // Istanbul 23.12
            Row(2026, 12, 21, 9, 0, 10m),       // Istanbul 21.12
        };

        var report = OrderSummaryReport.Build(new DateOnly(2026, 12, 21), new DateOnly(2026, 12, 23), rows);

        report.Days.Should().Equal(
            new DailyOrderTotalDto(new DateOnly(2026, 12, 21), 1, 10m),
            new DailyOrderTotalDto(new DateOnly(2026, 12, 22), 1, 50.00m),
            new DailyOrderTotalDto(new DateOnly(2026, 12, 23), 2, 100.15m));
        report.TotalOrderCount.Should().Be(4);
        report.TotalGrandTotal.Should().Be(160.15m);
    }

    [Fact]
    public void Statuses_are_split_in_workflow_order_and_cancelled_is_not_in_totals()
    {
        var day = new DateOnly(2026, 12, 23);
        var rows = new[]
        {
            Row(2026, 12, 23, 8, 0, 999m, OrderStatus.Cancelled),
            Row(2026, 12, 23, 9, 0, 10m, OrderStatus.Approved),
            Row(2026, 12, 23, 9, 0, 1.50m),
            Row(2026, 12, 23, 9, 0, 2.25m),
            Row(2026, 12, 22, 9, 0, 5m, OrderStatus.Cancelled), // aralık dışı
        };

        var report = OrderSummaryReport.Build(day, day, rows);

        report.ByStatus.Should().Equal(
            new StatusOrderTotalDto(OrderStatus.Submitted, 2, 3.75m),
            new StatusOrderTotalDto(OrderStatus.Approved, 1, 10m),
            new StatusOrderTotalDto(OrderStatus.Cancelled, 1, 999m));
        report.Days.Should().Equal(new DailyOrderTotalDto(day, 3, 13.75m));
        report.TotalOrderCount.Should().Be(3);
        report.TotalGrandTotal.Should().Be(13.75m);
    }

    [Fact]
    public void Rows_outside_range_are_ignored_and_empty_range_gives_zero_totals()
    {
        var rows = new[] { Row(2026, 12, 22, 21, 0, 99m) }; // Istanbul 23.12

        var report = OrderSummaryReport.Build(new DateOnly(2026, 12, 20), new DateOnly(2026, 12, 22), rows);

        report.Days.Should().BeEmpty();
        report.TotalOrderCount.Should().Be(0);
        report.TotalGrandTotal.Should().Be(0m);
        report.ByStatus.Should().BeEmpty();
    }

    [Fact]
    public void Months_follow_istanbul_month_and_add_up_to_day_totals()
    {
        var rows = new[]
        {
            Row(2026, 10, 31, 20, 59, 10m),     // Istanbul 31.10 23:59
            Row(2026, 10, 31, 21, 0, 20.50m),   // Istanbul 01.11 00:00
            Row(2026, 11, 15, 9, 0, 5m),
            Row(2026, 11, 16, 9, 0, 900m, OrderStatus.Cancelled),
            Row(2026, 12, 31, 21, 0, 7.25m),    // Istanbul 01.01.2027
        };

        var report = OrderSummaryReport.Build(new DateOnly(2026, 10, 1), new DateOnly(2027, 1, 31), rows);

        report.Months.Should().Equal(
            new MonthlyOrderTotalDto(new DateOnly(2026, 10, 1), 1, 10m),
            new MonthlyOrderTotalDto(new DateOnly(2026, 11, 1), 2, 25.50m),
            new MonthlyOrderTotalDto(new DateOnly(2027, 1, 1), 1, 7.25m));
        report.Months.Sum(m => m.GrandTotal).Should().Be(report.TotalGrandTotal);
        report.Months.Sum(m => m.OrderCount).Should().Be(report.TotalOrderCount);
    }
}
