using KatalogSiparis.Domain.Common;

namespace KatalogSiparis.UnitTests.Domain;

public class Ean13Tests
{
    [Theory]
    [InlineData("8690000000012")]
    [InlineData("8690000000029")]
    [InlineData("4006381333931")]
    public void IsValid_returns_true_for_correct_check_digit(string barcode) =>
        Ean13.IsValid(barcode).Should().BeTrue();

    [Theory]
    [InlineData("8690000000011")] // yanlış kontrol hanesi
    [InlineData("869000000001")]  // 12 hane
    [InlineData("86900000000122")] // 14 hane
    [InlineData("869000000001A")]
    [InlineData("")]
    [InlineData(null)]
    public void IsValid_returns_false_for_invalid_input(string? barcode) =>
        Ean13.IsValid(barcode).Should().BeFalse();

    [Fact]
    public void WithCheckDigit_appends_correct_digit() =>
        Ean13.WithCheckDigit("869000000001").Should().Be("8690000000012");

    [Fact]
    public void WithCheckDigit_rejects_wrong_length()
    {
        var act = () => Ean13.WithCheckDigit("123");
        act.Should().Throw<ArgumentException>();
    }
}
