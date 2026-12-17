using FluentValidation;
using KatalogSiparis.Application.Pricing;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.UnitTests.Application;

public class PriceListValidatorTests
{
    private static readonly IServiceProvider Services =
        KatalogSiparis.Application.DependencyInjection.AddApplication(new ServiceCollection()).BuildServiceProvider();

    private static readonly DateTimeOffset Now = new(2026, 1, 1, 0, 0, 0, TimeSpan.Zero);

    private static IValidator<T> Validator<T>() => Services.GetRequiredService<IValidator<T>>();

    private static UpdatePriceListInput ValidUpdate => new("Liste", false, null, null, [1, 2, 3]);

    [Fact]
    public void Valid_create_and_update_pass()
    {
        Validator<PriceListInput>().Validate(new PriceListInput("Liste", true, Now, Now.AddDays(1))).IsValid.Should().BeTrue();
        Validator<UpdatePriceListInput>().Validate(ValidUpdate).IsValid.Should().BeTrue();
    }

    [Theory]
    [InlineData("")]
    [InlineData("   ")]
    public void Name_is_required(string name) =>
        Validator<PriceListInput>().Validate(new PriceListInput(name)).Errors.Should().Contain(e => e.PropertyName == "Name");

    [Fact]
    public void Name_has_100_char_limit()
    {
        Validator<PriceListInput>().Validate(new PriceListInput(new string('a', 100))).IsValid.Should().BeTrue();
        Validator<PriceListInput>().Validate(new PriceListInput(new string('a', 101))).Errors
            .Should().Contain(e => e.PropertyName == "Name");
    }

    [Fact]
    public void ValidFrom_must_be_before_ValidTo()
    {
        Validator<PriceListInput>().Validate(new PriceListInput("L", false, Now, Now)).Errors
            .Should().ContainSingle(e => e.PropertyName == "ValidTo" && e.ErrorMessage == "Başlangıç tarihi bitişten önce olmalıdır.");
        Validator<PriceListInput>().Validate(new PriceListInput("L", false, Now.AddDays(1), Now)).IsValid.Should().BeFalse();
        Validator<UpdatePriceListInput>().Validate(ValidUpdate with { ValidFrom = Now, ValidTo = Now.AddSeconds(-1) }).IsValid.Should().BeFalse();
    }

    [Fact]
    public void Open_ended_ranges_are_valid()
    {
        Validator<PriceListInput>().Validate(new PriceListInput("L", false, Now, null)).IsValid.Should().BeTrue();
        Validator<PriceListInput>().Validate(new PriceListInput("L", false, null, Now)).IsValid.Should().BeTrue();
    }

    [Fact]
    public void Update_requires_row_version() =>
        Validator<UpdatePriceListInput>().Validate(ValidUpdate with { RowVersion = [] }).Errors
            .Should().Contain(e => e.PropertyName == "RowVersion");

    [Theory]
    [InlineData("0.01", true)]
    [InlineData("89.90", true)]
    [InlineData("1000000", true)]
    [InlineData("0", false)]
    [InlineData("-1", false)]
    [InlineData("10.001", false)]
    [InlineData("1000000.01", false)]
    public void Item_price_rules(string price, bool valid) =>
        Validator<PriceListItemInput>().Validate(new PriceListItemInput(decimal.Parse(price, System.Globalization.CultureInfo.InvariantCulture)))
            .IsValid.Should().Be(valid);

    [Fact]
    public void Item_price_with_three_decimals_gets_turkish_message() =>
        Validator<PriceListItemInput>().Validate(new PriceListItemInput(1.234m)).Errors
            .Should().ContainSingle(e => e.ErrorMessage == "Fiyat en fazla 2 ondalık basamak olabilir.");
}
