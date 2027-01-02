using FluentValidation;
using KatalogSiparis.Application.Auth;
using KatalogSiparis.Application.Users;
using KatalogSiparis.Domain.Enums;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.UnitTests.Application;

public class UserValidatorTests
{
    private static readonly IServiceProvider Services =
        KatalogSiparis.Application.DependencyInjection.AddApplication(new ServiceCollection()).BuildServiceProvider();

    private static readonly CreateUserInput ValidUser =
        new("yeni@katalog.local", "Gecerli-sifre-1", "Yeni Kullanıcı", UserRole.Staff);

    private static IValidator<T> Validator<T>() => Services.GetRequiredService<IValidator<T>>();

    [Fact]
    public void Valid_user_passes() =>
        Validator<CreateUserInput>().Validate(ValidUser).IsValid.Should().BeTrue();

    [Fact]
    public void Dealer_with_customer_passes() =>
        Validator<CreateUserInput>().Validate(ValidUser with { Role = UserRole.Dealer, CustomerId = 1 }).IsValid.Should().BeTrue();

    [Theory]
    [InlineData("")]
    [InlineData("kisa-1")]               // 10 karakterden kısa
    [InlineData("password123")]          // yaygın listede
    [InlineData("PassWord123")]
    [InlineData("1234567890123")]        // ardışık
    [InlineData("zyxwvutsrqpo")]
    [InlineData("aaaaaaaaaaaa")]         // tek harf
    [InlineData("Katalog2026!")]         // firma kelimesi + yıl
    [InlineData("SİPARİŞ-2026")]
    [InlineData("yeni-hesabim-42")]      // e-postanın adı ("yeni")
    public void Weak_password_fails(string password) =>
        Validator<CreateUserInput>().Validate(ValidUser with { Password = password })
            .Errors.Should().Contain(e => e.PropertyName == "Password");

    /// <summary>ASVS 6.2.5: harf, rakam veya simge zorunlu değildir; uzun ve tahmin edilmez olması yeterlidir.</summary>
    [Theory]
    [InlineData("mavi deniz kopru")]
    [InlineData("7305918264470")]
    [InlineData("katalog masam limon agaci")]
    public void Long_unpredictable_password_passes_without_composition_rules(string password) =>
        Validator<CreateUserInput>().Validate(ValidUser with { Password = password }).IsValid.Should().BeTrue();

    [Theory]
    [InlineData("")]
    [InlineData("eposta-degil")]
    public void Invalid_email_fails(string email) =>
        Validator<CreateUserInput>().Validate(ValidUser with { Email = email })
            .Errors.Should().Contain(e => e.PropertyName == "Email");

    [Fact]
    public void Dealer_without_customer_fails() =>
        Validator<CreateUserInput>().Validate(ValidUser with { Role = UserRole.Dealer })
            .Errors.Should().Contain(e => e.PropertyName == "CustomerId");

    [Theory]
    [InlineData(UserRole.Admin)]
    [InlineData(UserRole.Staff)]
    [InlineData(UserRole.SalesRep)]
    public void Non_dealer_with_customer_fails(UserRole role) =>
        Validator<CreateUserInput>().Validate(ValidUser with { Role = role, CustomerId = 1 })
            .Errors.Should().Contain(e => e.PropertyName == "CustomerId");

    [Fact]
    public void Undefined_role_fails() =>
        Validator<CreateUserInput>().Validate(ValidUser with { Role = (UserRole)99 })
            .Errors.Should().Contain(e => e.PropertyName == "Role");

    [Fact]
    public void Update_requires_row_version_and_same_role_rules()
    {
        var result = Validator<UpdateUserInput>().Validate(new UpdateUserInput("", UserRole.Dealer, null, true, []));

        result.Errors.Select(e => e.PropertyName).Should().Contain(["FullName", "CustomerId", "RowVersion"]);
    }

    [Theory]
    [InlineData(UserRole.Admin, null, true)]
    [InlineData(UserRole.Admin, false, true)]
    [InlineData(UserRole.Admin, true, false)]
    [InlineData(UserRole.Staff, null, true)]
    [InlineData(UserRole.Staff, false, true)]
    [InlineData(UserRole.Staff, true, true)]
    [InlineData(UserRole.SalesRep, null, true)]
    [InlineData(UserRole.SalesRep, false, true)]
    [InlineData(UserRole.SalesRep, true, true)]
    [InlineData(UserRole.Dealer, null, true)]
    [InlineData(UserRole.Dealer, false, true)]
    [InlineData(UserRole.Dealer, true, false)]
    public void Order_status_permission_is_only_for_staff_and_sales_rep(UserRole role, bool? permission, bool valid)
    {
        int? customerId = role == UserRole.Dealer ? 1 : null;
        var create = Validator<CreateUserInput>().Validate(
            ValidUser with { Role = role, CustomerId = customerId, CanChangeOrderStatus = permission });
        var update = Validator<UpdateUserInput>().Validate(
            new UpdateUserInput("Ad Soyad", role, customerId, true, [1], permission));

        foreach (var result in new[] { create, update })
        {
            result.IsValid.Should().Be(valid);
            if (!valid)
            {
                result.Errors.Should().ContainSingle().Which.PropertyName.Should().Be("CanChangeOrderStatus");
            }
        }
    }

    [Theory]
    [InlineData("", "x", "Email")]
    [InlineData("a@b.c", "", "Password")]
    public void Login_requires_email_and_password(string email, string password, string property) =>
        Validator<LoginInput>().Validate(new LoginInput(email, password))
            .Errors.Should().Contain(e => e.PropertyName == property);
}
