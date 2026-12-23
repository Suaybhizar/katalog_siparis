using FluentValidation;
using KatalogSiparis.Application.Orders;
using KatalogSiparis.Domain.Enums;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.UnitTests.Application;

public class ChangeOrderStatusValidatorTests
{
    private static readonly IServiceProvider Services =
        KatalogSiparis.Application.DependencyInjection.AddApplication(new ServiceCollection()).BuildServiceProvider();

    private static IValidator<ChangeOrderStatusInput> Validator =>
        Services.GetRequiredService<IValidator<ChangeOrderStatusInput>>();

    [Fact]
    public void Valid_input_passes() =>
        Validator.Validate(new ChangeOrderStatusInput(OrderStatus.Approved, "Tamam")).IsValid.Should().BeTrue();

    [Fact]
    public void Missing_status_fails() =>
        Validator.Validate(new ChangeOrderStatusInput(null)).Errors
            .Should().ContainSingle(e => e.PropertyName == "ToStatus" && e.ErrorMessage == "Yeni durum (toStatus) zorunludur.");

    [Fact]
    public void Unknown_status_value_fails() =>
        Validator.Validate(new ChangeOrderStatusInput((OrderStatus)99)).IsValid.Should().BeFalse();

    [Fact]
    public void Note_is_limited_to_500_characters()
    {
        Validator.Validate(new ChangeOrderStatusInput(OrderStatus.Cancelled, new string('a', 500))).IsValid.Should().BeTrue();
        Validator.Validate(new ChangeOrderStatusInput(OrderStatus.Cancelled, new string('a', 501))).IsValid.Should().BeFalse();
    }
}
