using FluentValidation;
using KatalogSiparis.Application.Customers;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.UnitTests.Application;

public class CustomerValidatorTests
{
    private static readonly IServiceProvider Services =
        KatalogSiparis.Application.DependencyInjection.AddApplication(new ServiceCollection()).BuildServiceProvider();

    private static readonly UpdateCustomerInput Valid =
        new("Unvan", null, null, null, null, null, null, null, null, true, [1, 2, 3]);

    private static IValidator<T> Validator<T>() => Services.GetRequiredService<IValidator<T>>();

    [Fact]
    public void Valid_update_passes() =>
        Validator<UpdateCustomerInput>().Validate(Valid).IsValid.Should().BeTrue();

    [Fact]
    public void Update_requires_row_version() =>
        Validator<UpdateCustomerInput>().Validate(Valid with { RowVersion = [] })
            .Errors.Should().Contain(e => e.PropertyName == "RowVersion");

    [Fact]
    public void Update_requires_title() =>
        Validator<UpdateCustomerInput>().Validate(Valid with { Title = "" })
            .Errors.Should().Contain(e => e.PropertyName == "Title");

    [Fact]
    public void Update_applies_the_same_profile_rules_as_create()
    {
        var update = Validator<UpdateCustomerInput>().Validate(Valid with
        {
            Title = new string('x', 201),
            TaxNumber = "12ab",
            Email = "bozuk",
            Phone = new string('1', 21),
            City = new string('c', 51),
            Address = new string('a', 501),
            TaxOffice = new string('v', 101),
        });
        var create = Validator<CustomerInput>().Validate(new CustomerInput("K1", new string('x', 201), "12ab", new string('v', 101),
            new string('1', 21), "bozuk", new string('a', 501), new string('c', 51)));

        string[] expected = ["Title", "TaxNumber", "Email", "Phone", "City", "Address", "TaxOffice"];
        update.Errors.Select(e => e.PropertyName).Distinct().Should().BeEquivalentTo(expected);
        create.Errors.Select(e => e.PropertyName).Distinct().Should().BeEquivalentTo(expected);
    }

    [Fact]
    public void Create_still_requires_code() =>
        Validator<CustomerInput>().Validate(new CustomerInput("", "X")).Errors
            .Should().Contain(e => e.PropertyName == "Code");
}
