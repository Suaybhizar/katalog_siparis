using FluentValidation;
using KatalogSiparis.Application.Customers;
using KatalogSiparis.Application.Products;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.UnitTests.Application;

public class RegistrationValidatorTests
{
    private static readonly IServiceProvider Services =
        KatalogSiparis.Application.DependencyInjection.AddApplication(new ServiceCollection()).BuildServiceProvider();

    private static readonly ProductInput ValidProduct =
        new("8690000000012", "Krem", BrandId: 1, CategoryId: 1, Unit: "Adet", PackSize: 1, VatRate: 20m, BasePrice: 0m);

    private static IValidator<T> Validator<T>() => Services.GetRequiredService<IValidator<T>>();

    [Fact]
    public void Valid_product_passes() =>
        Validator<ProductInput>().Validate(ValidProduct).IsValid.Should().BeTrue();

    [Theory]
    [InlineData("", "Barcode")]
    [InlineData("869000000001A", "Barcode")]
    [InlineData("8690000000011", "Barcode")] // kontrol hanesi 2 olmalı
    [InlineData("123456789012345678901234567890123", "Barcode")] // 33 hane
    public void Invalid_barcode_fails(string barcode, string property) =>
        Validator<ProductInput>().Validate(ValidProduct with { Barcode = barcode })
            .Errors.Should().Contain(e => e.PropertyName == property);

    [Theory]
    [InlineData("96385074")]       // EAN-8
    [InlineData("18690000000019")] // 14 haneli koli kodu
    [InlineData("1001")]           // iç kod
    public void Barcodes_of_other_lengths_pass(string barcode) =>
        Validator<ProductInput>().Validate(ValidProduct with { Barcode = barcode }).IsValid.Should().BeTrue();

    [Fact]
    public void Update_requires_row_version_and_shares_field_rules()
    {
        var errors = Validator<UpdateProductInput>()
            .Validate(new UpdateProductInput("", 1, 1, "Adet", 1, 20m, -1m, true, [])).Errors.Select(e => e.PropertyName);

        errors.Should().Contain([nameof(UpdateProductInput.Name), nameof(UpdateProductInput.BasePrice), nameof(UpdateProductInput.RowVersion)]);
    }

    [Theory]
    [InlineData(-0.01, 20, 1)]
    [InlineData(1.005, 20, 1)]   // 3 ondalık hane
    [InlineData(1000000.01, 20, 1)]
    [InlineData(1, 100.01, 1)]
    [InlineData(1, -1, 1)]
    [InlineData(1, 20, 0)]
    public void Out_of_range_numbers_fail(double price, double vat, int packSize) =>
        Validator<ProductInput>().Validate(ValidProduct with { BasePrice = (decimal)price, VatRate = (decimal)vat, PackSize = packSize })
            .IsValid.Should().BeFalse();

    [Theory]
    [InlineData(0, 0)]
    [InlineData(100, 999999.99)]
    public void Boundary_numbers_pass(double vat, double price) =>
        Validator<ProductInput>().Validate(ValidProduct with { VatRate = (decimal)vat, BasePrice = (decimal)price })
            .IsValid.Should().BeTrue();

    [Fact]
    public void Valid_customer_passes() =>
        Validator<CustomerInput>().Validate(new CustomerInput("C100", "Örnek", TaxNumber: "12345678901", Email: "a@b.com"))
            .IsValid.Should().BeTrue();

    [Theory]
    [InlineData("", "Unvan", null, null)]
    [InlineData("123456789012345678901", "Unvan", null, null)] // 21 karakter
    [InlineData("C100", "", null, null)]
    [InlineData("C100", "Unvan", "123", null)]
    [InlineData("C100", "Unvan", null, "eposta-degil")]
    public void Invalid_customer_fails(string code, string title, string? taxNumber, string? email) =>
        Validator<CustomerInput>().Validate(new CustomerInput(code, title, TaxNumber: taxNumber, Email: email))
            .IsValid.Should().BeFalse();
}
