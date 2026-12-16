using System.Text.Json;
using FluentValidation;
using KatalogSiparis.Application.Catalog;
using KatalogSiparis.Application.Common.Json;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.UnitTests.Application;

public sealed class CatalogTests
{
    private static readonly IValidator<ProductListQuery> Validator =
        KatalogSiparis.Application.DependencyInjection.AddApplication(new ServiceCollection())
            .BuildServiceProvider().GetRequiredService<IValidator<ProductListQuery>>();

    // ---------- Para JSON'u (D-030) ----------

    private sealed record Money([property: System.Text.Json.Serialization.JsonConverter(typeof(MoneyJsonConverter))] decimal Value);

    [Theory]
    [InlineData("75", "75.00")]
    [InlineData("0", "0.00")]
    [InlineData("1234.5", "1234.50")]
    [InlineData("1.005", "1.01")] // yarım kuruş yukarı (AwayFromZero)
    [InlineData("-3.2", "-3.20")]
    public void Money_is_written_as_invariant_string_with_two_decimals(string input, string expected) =>
        JsonSerializer.Serialize(new Money(decimal.Parse(input, System.Globalization.CultureInfo.InvariantCulture)))
            .Should().Be($"{{\"Value\":\"{expected}\"}}");

    [Theory]
    [InlineData("{\"Value\":\"89.90\"}")]
    [InlineData("{\"Value\":89.90}")]
    public void Money_reads_string_or_number(string json) =>
        JsonSerializer.Deserialize<Money>(json)!.Value.Should().Be(89.90m);

    [Theory]
    [InlineData("{\"Value\":\"89,90\"}")]
    [InlineData("{\"Value\":\"abc\"}")]
    [InlineData("{\"Value\":true}")]
    public void Malformed_money_is_rejected(string json) =>
        FluentActions.Invoking(() => JsonSerializer.Deserialize<Money>(json)).Should().Throw<JsonException>();

    // ---------- Sorgu doğrulama ----------

    [Fact]
    public void Default_query_is_valid() => Validator.Validate(new ProductListQuery()).IsValid.Should().BeTrue();

    [Theory]
    [InlineData("name")]
    [InlineData("priceAsc")]
    [InlineData("priceDesc")]
    public void Known_sorts_are_valid(string sort) => Validator.Validate(new ProductListQuery { Sort = sort }).IsValid.Should().BeTrue();

    [Fact]
    public void Hundred_barcodes_are_valid_but_not_more()
    {
        static string Codes(int n) => string.Join(',', Enumerable.Range(0, n).Select(i => (8690000001000L + i).ToString(System.Globalization.CultureInfo.InvariantCulture)));

        Validator.Validate(new ProductListQuery { Barcodes = Codes(100) }).IsValid.Should().BeTrue();
        Validator.Validate(new ProductListQuery { Barcodes = Codes(101) }).IsValid.Should().BeFalse();
    }

    [Fact]
    public void Barcode_list_is_trimmed_and_deduplicated() =>
        CatalogQueryService.SplitBarcodes(" 1, 2,,1 ,").Should().Equal("1", "2");

    // ---------- LIKE kaçışı ----------

    [Theory]
    [InlineData("şampuan", "şampuan")]
    [InlineData("%50", @"\%50")]
    [InlineData("a_b", @"a\_b")]
    [InlineData("[x]", @"\[x]")]
    [InlineData(@"c:\", @"c:\\")]
    public void Like_special_characters_are_escaped(string input, string expected) =>
        SqlServerProductSearch.EscapeLike(input).Should().Be(expected);
}
