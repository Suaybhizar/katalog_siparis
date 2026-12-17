using KatalogSiparis.Domain.Pricing;

namespace KatalogSiparis.UnitTests.Domain;

public class LineAmountsTests
{
    [Fact]
    public void Without_discount_net_equals_gross_and_vat_is_on_net()
    {
        var a = LineAmounts.Calculate(unitPriceExVat: 89.90m, quantity: 3, vatRate: 20m, discountRate: 0m);

        a.GrossExVat.Should().Be(269.70m);
        a.Discount.Should().Be(0m);
        a.NetExVat.Should().Be(269.70m);
        a.Vat.Should().Be(53.94m);
        a.Total.Should().Be(323.64m);
    }

    [Fact]
    public void Discount_is_taken_before_vat()
    {
        // 100 × 2 = 200; %10 iskonto = 20; net 180; %20 KDV = 36
        var a = LineAmounts.Calculate(100m, 2, 20m, 10m);

        a.Discount.Should().Be(20m);
        a.NetExVat.Should().Be(180m);
        a.Vat.Should().Be(36m);
        a.Total.Should().Be(216m);
    }

    [Fact]
    public void Half_cent_discount_rounds_away_from_zero()
    {
        // 0,25 × 1 × %10 = 0,025 → 0,03
        var a = LineAmounts.Calculate(0.25m, 1, 0m, 10m);

        a.Discount.Should().Be(0.03m);
        a.NetExVat.Should().Be(0.22m);
    }

    [Fact]
    public void Half_cent_vat_rounds_away_from_zero()
    {
        // 0,05 × %10 = 0,005 → 0,01
        var a = LineAmounts.Calculate(0.05m, 1, 10m, 0m);

        a.Vat.Should().Be(0.01m);
    }

    [Fact]
    public void Gross_is_rounded_when_unit_price_has_more_than_two_decimals()
    {
        // 1,005 × 1 = 1,005 → 1,01
        var a = LineAmounts.Calculate(1.005m, 1, 0m, 0m);

        a.GrossExVat.Should().Be(1.01m);
    }

    [Fact]
    public void Full_discount_gives_zero_net_and_zero_vat()
    {
        var a = LineAmounts.Calculate(45.50m, 4, 20m, 100m);

        a.Discount.Should().Be(182m);
        a.NetExVat.Should().Be(0m);
        a.Vat.Should().Be(0m);
        a.Total.Should().Be(0m);
    }

    [Fact]
    public void Large_quantity_keeps_exact_decimal()
    {
        var a = LineAmounts.Calculate(12.34m, 100_000, 20m, 7.5m);

        a.GrossExVat.Should().Be(1_234_000m);
        a.Discount.Should().Be(92_550m);
        a.NetExVat.Should().Be(1_141_450m);
        a.Vat.Should().Be(228_290m);
        a.Total.Should().Be(1_369_740m);
    }

    [Fact]
    public void Net_plus_discount_equals_gross()
    {
        var a = LineAmounts.Calculate(33.33m, 7, 18m, 12.5m);

        (a.NetExVat + a.Discount).Should().Be(a.GrossExVat);
        a.Total.Should().Be(a.NetExVat + a.Vat);
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-1)]
    public void Rejects_non_positive_quantity(int quantity)
    {
        var act = () => LineAmounts.Calculate(10m, quantity, 20m, 0m);
        act.Should().Throw<ArgumentOutOfRangeException>().WithParameterName(nameof(quantity));
    }

    [Fact]
    public void Rejects_negative_unit_price()
    {
        var act = () => LineAmounts.Calculate(-0.01m, 1, 20m, 0m);
        act.Should().Throw<ArgumentOutOfRangeException>().WithParameterName("unitPriceExVat");
    }

    [Theory]
    [InlineData(-0.01)]
    [InlineData(100.01)]
    public void Rejects_vat_rate_outside_0_to_100(decimal vatRate)
    {
        var act = () => LineAmounts.Calculate(10m, 1, vatRate, 0m);
        act.Should().Throw<ArgumentOutOfRangeException>().WithParameterName(nameof(vatRate));
    }

    [Theory]
    [InlineData(-0.01)]
    [InlineData(100.01)]
    public void Rejects_discount_rate_outside_0_to_100(decimal discountRate)
    {
        var act = () => LineAmounts.Calculate(10m, 1, 20m, discountRate);
        act.Should().Throw<ArgumentOutOfRangeException>().WithParameterName(nameof(discountRate));
    }
}
