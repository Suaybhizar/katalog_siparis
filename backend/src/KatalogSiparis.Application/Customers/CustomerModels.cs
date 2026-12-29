using FluentValidation;

namespace KatalogSiparis.Application.Customers;

/// <summary>Liste satırı. KVKK: VKN, telefon, e-posta, adres listelenmez.</summary>
public sealed record CustomerListItemDto(
    int Id,
    string Code,
    string Title,
    string? City,
    int? PriceListId,
    string? PriceListName,
    bool IsActive);

/// <summary>Müşteri detayı. Denetim alanları (CreatedBy vb.) dışarı çıkmaz.</summary>
public sealed record CustomerDto(
    int Id,
    string Code,
    string Title,
    string? TaxNumber,
    string? TaxOffice,
    string? Phone,
    string? Email,
    string? Address,
    string? City,
    int? PriceListId,
    string? PriceListName,
    int? SalesRepUserId,
    string? SalesRepName,
    bool IsActive,
    byte[] RowVersion);

/// <summary>Silinmiş müşteri (yalnızca admin). <paramref name="AnonymizedAt"/> doluysa kişisel veri kaldırılmıştır.</summary>
public sealed record DeletedCustomerDto(
    int Id, string Code, string Title, string? City, DateTime? DeletedAt, DateTime? AnonymizedAt, byte[] RowVersion);

public sealed record AnonymizeCustomerInput(byte[] RowVersion);

/// <summary>Müşteri güncelleme. Kod değişmez. <see cref="RowVersion"/> okunan sürüm (eşzamanlılık).</summary>
public sealed record UpdateCustomerInput(
    string Title,
    string? TaxNumber,
    string? TaxOffice,
    string? Phone,
    string? Email,
    string? Address,
    string? City,
    int? PriceListId,
    int? SalesRepUserId,
    bool IsActive,
    byte[] RowVersion) : ICustomerProfileInput;

internal sealed class UpdateCustomerInputValidator : AbstractValidator<UpdateCustomerInput>
{
    public UpdateCustomerInputValidator()
    {
        Include(new CustomerProfileInputValidator());
        RuleFor(c => c.RowVersion).NotEmpty().WithMessage("Kayıt sürümü (rowVersion) zorunludur.");
    }
}
