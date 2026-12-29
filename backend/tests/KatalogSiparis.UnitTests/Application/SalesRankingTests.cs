using KatalogSiparis.Application.Reports;

namespace KatalogSiparis.UnitTests.Application;

public sealed class SalesRankingTests
{
    [Fact]
    public void Customers_are_ranked_by_grand_total_then_id_and_limited()
    {
        var rows = new[]
        {
            new CustomerSalesRow(3, 1, 10m, 12m),
            new CustomerSalesRow(4, 9, 5m, 6m),
            new CustomerSalesRow(2, 1, 11m, 12m),
            new CustomerSalesRow(1, 1, 40m, 48m),
        };

        SalesRanking.Top(rows, 3).Select(r => r.CustomerId).Should().Equal(1, 2, 3);
    }

    [Theory]
    [InlineData(TopProductSort.Amount, new[] { 1, 2, 3, 4 })]
    [InlineData(TopProductSort.Quantity, new[] { 4, 2, 3, 1 })]
    public void Products_are_ranked_by_chosen_measure_with_stable_ties(TopProductSort sort, int[] expected)
    {
        var rows = new[]
        {
            new ProductSalesRow(3, 1, 10, 50m),
            new ProductSalesRow(4, 1, 99, 1m),
            new ProductSalesRow(2, 1, 10, 50m),
            new ProductSalesRow(1, 1, 2, 80m),
        };

        SalesRanking.Top(rows, sort, 10).Select(r => r.ProductId).Should().Equal(expected);
    }
}
