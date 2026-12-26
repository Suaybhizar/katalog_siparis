using KatalogSiparis.Application.Offline;
using KatalogSiparis.Application.Pricing;

namespace KatalogSiparis.UnitTests.Application;

public sealed class OfflinePriceServiceTests
{
    [Fact]
    public void Special_price_wins_over_customer_list()
    {
        var prices = OfflinePriceService.Resolve([("2", 30m)], [("1", 40m), ("2", 45m)]);

        prices.Should().Equal(
            new OfflinePriceDto("1", 40m, PriceSource.CustomerList),
            new OfflinePriceDto("2", 30m, PriceSource.Special));
    }

    [Fact]
    public void Customer_without_own_prices_has_no_rows() =>
        OfflinePriceService.Resolve([], []).Should().BeEmpty();
}
