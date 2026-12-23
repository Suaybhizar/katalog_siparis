using FluentValidation;
using KatalogSiparis.Application.Orders;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.UnitTests.Application;

public class CreateOrderValidatorTests
{
    private static readonly IServiceProvider Services =
        KatalogSiparis.Application.DependencyInjection.AddApplication(new ServiceCollection()).BuildServiceProvider();

    private static IValidator<CreateOrderInput> Validator => Services.GetRequiredService<IValidator<CreateOrderInput>>();

    private static CreateOrderInput Valid(params CreateOrderItemInput[] items) =>
        new(1, "anahtar-1234", items.Length == 0 ? [new CreateOrderItemInput("8690000000011", 1)] : items);

    private static IEnumerable<string> Errors(CreateOrderInput input) =>
        Validator.Validate(input).Errors.Select(e => e.PropertyName);

    [Fact]
    public void Valid_input_passes() =>
        Validator.Validate(Valid(new CreateOrderItemInput("8690000000011", 100_000, 12.5m))).IsValid.Should().BeTrue();

    [Fact]
    public void Customer_is_required() =>
        Errors(Valid() with { CustomerId = null }).Should().Contain("CustomerId");

    [Theory]
    [InlineData(null)]
    [InlineData("kisa-12")]
    [InlineData("bosluk iceren anahtar")]
    [InlineData("ozel_karakter_1")]
    public void Invalid_idempotency_key_fails(string? key) =>
        Errors(Valid() with { IdempotencyKey = key }).Should().ContainSingle(e => e == "IdempotencyKey");

    [Fact]
    public void Idempotency_key_length_limits()
    {
        Validator.Validate(Valid() with { IdempotencyKey = new string('a', 8) }).IsValid.Should().BeTrue();
        Validator.Validate(Valid() with { IdempotencyKey = new string('a', 64) }).IsValid.Should().BeTrue();
        Errors(Valid() with { IdempotencyKey = new string('a', 65) }).Should().Contain("IdempotencyKey");
    }

    [Fact]
    public void Note_is_limited_to_1000_characters()
    {
        Validator.Validate(Valid() with { Note = new string('a', 1000) }).IsValid.Should().BeTrue();
        Errors(Valid() with { Note = new string('a', 1001) }).Should().Contain("Note");
    }

    [Fact]
    public void Items_must_have_between_1_and_200_rows()
    {
        Errors(Valid() with { Items = [] }).Should().Contain("Items");
        Errors(Valid() with { Items = null }).Should().Contain("Items");
        var max = Enumerable.Range(0, 200).Select(i => new CreateOrderItemInput($"869{i:D10}", 1)).ToList();
        Validator.Validate(Valid() with { Items = max }).IsValid.Should().BeTrue();
        Errors(Valid() with { Items = [.. max, new CreateOrderItemInput("8691111111111", 1)] }).Should().Contain("Items");
    }

    [Fact]
    public void Duplicate_barcode_fails_with_barcode_in_message()
    {
        var result = Validator.Validate(Valid(new CreateOrderItemInput("8690000000011", 1), new CreateOrderItemInput("8690000000011", 2)));

        result.Errors.Should().ContainSingle(e => e.PropertyName == "Items" && e.ErrorMessage.Contains("8690000000011"));
    }

    [Theory]
    [InlineData(0)]
    [InlineData(-1)]
    [InlineData(100_001)]
    public void Quantity_out_of_range_fails(int quantity) =>
        Errors(Valid(new CreateOrderItemInput("8690000000011", quantity))).Should().ContainSingle(e => e == "Items[0].Quantity");

    [Theory]
    [InlineData("-0.01")]
    [InlineData("100.01")]
    [InlineData("10.555")]
    public void Discount_rate_out_of_range_or_too_precise_fails(string rate) =>
        Errors(Valid(new CreateOrderItemInput("8690000000011", 1, decimal.Parse(rate, System.Globalization.CultureInfo.InvariantCulture))))
            .Should().ContainSingle(e => e == "Items[0].DiscountRate");

    [Theory]
    [InlineData("0")]
    [InlineData("100")]
    [InlineData("10.50")]
    public void Discount_rate_limits_pass(string rate) =>
        Validator.Validate(Valid(new CreateOrderItemInput("8690000000011", 1, decimal.Parse(rate, System.Globalization.CultureInfo.InvariantCulture))))
            .IsValid.Should().BeTrue();

    [Fact]
    public void Empty_barcode_fails() =>
        Errors(Valid(new CreateOrderItemInput("", 1))).Should().Contain("Items[0].Barcode");
}
