using FluentValidation;

namespace KatalogSiparis.Application.Customers;

/// <summary>Ekleme ve güncellemede ortak alanlar; doğrulama kuralları tek yerde.</summary>
public interface ICustomerProfileInput
{
    string Title { get; }
    string? TaxNumber { get; }
    string? TaxOffice { get; }
    string? Phone { get; }
    string? Email { get; }
    string? Address { get; }
    string? City { get; }
}

/// <summary>Müşteri ekleme girdisi. Yalnızca izinli alanlar (mass assignment yok).</summary>
public sealed record CustomerInput(
    string Code,
    string Title,
    string? TaxNumber = null,
    string? TaxOffice = null,
    string? Phone = null,
    string? Email = null,
    string? Address = null,
    string? City = null,
    int? PriceListId = null,
    int? SalesRepUserId = null,
    bool IsActive = true) : ICustomerProfileInput;

internal sealed class CustomerProfileInputValidator : AbstractValidator<ICustomerProfileInput>
{
    public CustomerProfileInputValidator()
    {
        RuleFor(c => c.Title)
            .NotEmpty().WithMessage("Unvan zorunludur.")
            .MaximumLength(200).WithMessage("Unvan en fazla 200 karakter olabilir.");
        RuleFor(c => c.TaxNumber)
            .Matches("^[0-9]{10,11}$").WithMessage("Vergi numarası 10 (VKN) veya 11 (TCKN) haneli olmalıdır.")
            .When(c => !string.IsNullOrEmpty(c.TaxNumber));
        RuleFor(c => c.TaxOffice).MaximumLength(100).WithMessage("Vergi dairesi en fazla 100 karakter olabilir.");
        RuleFor(c => c.Phone).MaximumLength(20).WithMessage("Telefon en fazla 20 karakter olabilir.");
        RuleFor(c => c.Email)
            .MaximumLength(256).WithMessage("E-posta en fazla 256 karakter olabilir.")
            .EmailAddress().WithMessage("E-posta adresi geçersiz.")
            .When(c => !string.IsNullOrEmpty(c.Email));
        RuleFor(c => c.Address).MaximumLength(500).WithMessage("Adres en fazla 500 karakter olabilir.");
        RuleFor(c => c.City).MaximumLength(50).WithMessage("Şehir en fazla 50 karakter olabilir.");
    }
}

internal sealed class CustomerInputValidator : AbstractValidator<CustomerInput>
{
    public CustomerInputValidator()
    {
        RuleFor(c => c.Code)
            .NotEmpty().WithMessage("Müşteri kodu zorunludur.")
            .MaximumLength(20).WithMessage("Müşteri kodu en fazla 20 karakter olabilir.");
        Include(new CustomerProfileInputValidator());
    }
}
