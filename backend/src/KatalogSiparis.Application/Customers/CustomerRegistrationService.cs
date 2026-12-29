using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Customers;

/// <summary>
/// Müşteri eklemenin tek kapısı (API ve Faz 6 Excel aktarımı). Müşteri kodu benzersizdir:
/// aktif müşteri varsa 409, silinmiş müşteri varsa eski kayıt girdiyle güncellenip geri getirilir (D-024).
/// </summary>
public sealed class CustomerRegistrationService(
    IAppDbContext db,
    IValidator<CustomerInput> validator,
    ICurrentUser currentUser)
{
    public const string DuplicateMessage = "Bu müşteri koduyla kayıtlı bir müşteri zaten var.";

    public async Task<RegistrationResult<Customer>> AddAsync(CustomerInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        input = input with
        {
            Code = input.Code?.Trim() ?? "",
            Title = input.Title?.Trim() ?? "",
            TaxNumber = Clean(input.TaxNumber),
            TaxOffice = Clean(input.TaxOffice),
            Phone = Clean(input.Phone),
            Email = Clean(input.Email),
            Address = Clean(input.Address),
            City = Clean(input.City),
        };
        await RegistrationSupport.ValidateAsync(validator, input, cancellationToken);

        await CustomerSupport.EnsureReferencesAsync(db, input.PriceListId, input.SalesRepUserId, cancellationToken);

        var existing = await db.Customers
            .IgnoreQueryFilters()
            .SingleOrDefaultAsync(c => c.Code == input.Code, cancellationToken);

        // Anonimleştirilmiş kayıt geri getirilmez: eski siparişler yeni kişiye bağlanırdı.
        if (existing is { IsDeleted: false } or { AnonymizedAt: not null })
        {
            throw new ConflictException(DuplicateMessage);
        }

        if (existing is not null)
        {
            return await RestoreAsync(existing, input, cancellationToken);
        }

        var customer = new Customer { Code = input.Code, Title = input.Title };
        Apply(customer, input);
        db.Customers.Add(customer);
        await RegistrationSupport.SaveAsync(db, DuplicateMessage, cancellationToken, customer);
        return new(customer, Restored: false);
    }

    private async Task<RegistrationResult<Customer>> RestoreAsync(
        Customer customer, CustomerInput input, CancellationToken cancellationToken)
    {
        var oldValues = CustomerSupport.Snapshot(customer);

        customer.IsDeleted = false;
        customer.DeletedAt = null;
        Apply(customer, input);

        // Müşteriyle birlikte gizlenen özel fiyatlar silinmedi; geri gelir ve sayısı denetim kaydına yazılır.
        var customerPrices = await db.CustomerProductPrices.IgnoreQueryFilters()
            .CountAsync(c => c.CustomerId == customer.Id && !c.Product!.IsDeleted, cancellationToken);

        var audit = RegistrationSupport.RestoredAudit(currentUser, nameof(Customer), customer.Id, oldValues,
            new { Values = CustomerSupport.Snapshot(customer), RestoredCustomerPrices = customerPrices });
        db.AuditLogs.Add(audit);

        await RegistrationSupport.SaveAsync(db, DuplicateMessage, cancellationToken, customer, audit);
        return new(customer, Restored: true);
    }

    private static void Apply(Customer customer, CustomerInput input)
    {
        customer.Title = input.Title;
        customer.TaxNumber = input.TaxNumber;
        customer.TaxOffice = input.TaxOffice;
        customer.Phone = input.Phone;
        customer.Email = input.Email;
        customer.Address = input.Address;
        customer.City = input.City;
        customer.PriceListId = input.PriceListId;
        customer.SalesRepUserId = input.SalesRepUserId;
        customer.IsActive = input.IsActive;
    }

    private static string? Clean(string? value) => CustomerSupport.Clean(value);
}
