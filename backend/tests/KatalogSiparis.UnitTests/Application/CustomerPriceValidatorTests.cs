using FluentValidation;
using KatalogSiparis.Application.Pricing;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.UnitTests.Application;

public class CustomerPriceValidatorTests
{
    private static readonly IServiceProvider Services =
        KatalogSiparis.Application.DependencyInjection.AddApplication(new ServiceCollection()).BuildServiceProvider();

    private static IValidator<CustomerPriceInput> Validator => Services.GetRequiredService<IValidator<CustomerPriceInput>>();

    [Theory]
    [InlineData("0.01", true)]
    [InlineData("89.90", true)]
    [InlineData("1000000", true)]
    [InlineData("0", false)]
    [InlineData("-1", false)]
    [InlineData("10.001", false)]
    [InlineData("1000000.01", false)]
    public void Price_rules(string price, bool valid) =>
        Validator.Validate(new CustomerPriceInput(decimal.Parse(price, System.Globalization.CultureInfo.InvariantCulture)))
            .IsValid.Should().Be(valid);

    [Fact]
    public void Messages_match_list_item_rules()
    {
        Validator.Validate(new CustomerPriceInput(1.234m)).Errors
            .Should().ContainSingle(e => e.PropertyName == "Price" && e.ErrorMessage == "Fiyat en fazla 2 ondalık basamak olabilir.");
        Validator.Validate(new CustomerPriceInput(0m)).Errors
            .Should().ContainSingle(e => e.ErrorMessage == "Fiyat sıfırdan büyük olmalıdır.");
        Validator.Validate(new CustomerPriceInput(2_000_000m)).Errors
            .Should().ContainSingle(e => e.ErrorMessage == "Fiyat en fazla 1.000.000 olabilir.");
    }
}
