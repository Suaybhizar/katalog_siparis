using KatalogSiparis.Application.Common.Time;
using KatalogSiparis.Application.Reports;

namespace KatalogSiparis.UnitTests.Application;

public sealed class OrderSummaryReportTests
{
    private static OrderSummaryRow Row(int year, int month, int day, int hour, int minute, decimal total) =>
        new(new DateTime(year, month, day, hour, minute, 0, DateTimeKind.Utc), total);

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
    public void Rows_outside_range_are_ignored_and_empty_range_gives_zero_totals()
    {
        var rows = new[] { Row(2026, 12, 22, 21, 0, 99m) }; // Istanbul 23.12

        var report = OrderSummaryReport.Build(new DateOnly(2026, 12, 20), new DateOnly(2026, 12, 22), rows);

        report.Days.Should().BeEmpty();
        report.TotalOrderCount.Should().Be(0);
        report.TotalGrandTotal.Should().Be(0m);
    }
}
