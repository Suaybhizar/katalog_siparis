using KatalogSiparis.Application.Pricing;

namespace KatalogSiparis.UnitTests.Application;

/// <summary>Fiyat önceliği (CLAUDE.md §4): müşteriye özel → müşterinin listesi → varsayılan liste → temel fiyat.</summary>
public sealed class PricePriorityTests
{
    [Fact]
    public void Special_price_wins_over_everything() =>
        PricePriority.Pick(70m, 80m, 90m, 100m).Should().Be(new ResolvedPrice(70m, PriceSource.Special));

    [Fact]
    public void Customer_list_wins_over_default_list_and_base() =>
        PricePriority.Pick(null, 80m, 90m, 100m).Should().Be(new ResolvedPrice(80m, PriceSource.CustomerList));

    [Fact]
    public void Default_list_wins_over_base() =>
        PricePriority.Pick(null, null, 90m, 100m).Should().Be(new ResolvedPrice(90m, PriceSource.DefaultList));

    [Fact]
    public void Base_price_is_the_fallback() =>
        PricePriority.Pick(null, null, null, 100m).Should().Be(new ResolvedPrice(100m, PriceSource.Base));

    [Fact]
    public void Zero_is_a_real_price_not_a_missing_one() =>
        PricePriority.Pick(0m, 80m, 90m, 100m).Should().Be(new ResolvedPrice(0m, PriceSource.Special));

    [Fact]
    public void Higher_priority_wins_even_when_more_expensive() =>
        PricePriority.Pick(120m, 80m, 90m, 100m).Price.Should().Be(120m);

    private static readonly DateTime Now = new(2026, 12, 16, 12, 0, 0, DateTimeKind.Utc);

    [Theory]
    [InlineData(null, null, true)]
    [InlineData(-1, null, true)]
    [InlineData(null, 1, true)]
    [InlineData(0, null, true)] // başlangıç anı dahil
    [InlineData(null, 0, false)] // bitiş anı hariç
    [InlineData(1, null, false)] // henüz başlamadı
    [InlineData(null, -1, false)] // süresi doldu
    [InlineData(-2, -1, false)]
    public void List_validity_window(int? fromOffsetHours, int? toOffsetHours, bool expected) =>
        PricePriority.IsActive(
                fromOffsetHours is { } f ? Now.AddHours(f) : null,
                toOffsetHours is { } t ? Now.AddHours(t) : null,
                Now)
            .Should().Be(expected);
}
