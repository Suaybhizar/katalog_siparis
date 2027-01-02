using System.Globalization;
using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Customers;

/// <summary>
/// Müşteri API'sinin servisi. Okuma sorguları her zaman <see cref="CustomerAccess.Visible"/> ile başlar (D-036);
/// görünmeyen ve olmayan müşteri aynı 404'ü alır. Yazma yetkisi API'de (AdminOnly).
/// Denetim kaydına kişisel veri değeri yazılmaz (KVKK).
/// </summary>
public sealed class CustomerService(
    IAppDbContext db,
    CustomerAccess access,
    ICustomerSearch search,
    CustomerRegistrationService registration,
    IValidator<UpdateCustomerInput> updateValidator,
    ICurrentUser currentUser)
{
    public const string NotFoundMessage = "Müşteri bulunamadı.";
    public const string ActiveDealerUserMessage = "Bu müşteriye bağlı aktif bayi kullanıcısı var; önce kullanıcıyı pasif yapın.";
    public const int MaxSearchLength = 100;

    public const string ViewedAction = "Müşteri görüntülendi";
    public const string CreatedAction = "Müşteri eklendi";
    public const string UpdatedAction = "Müşteri güncellendi";
    public const string DeletedAction = "Müşteri silindi";

    public async Task<PagedResult<CustomerListItemDto>> ListAsync(
        int page, int pageSize, string? q, bool? isActive, CancellationToken cancellationToken = default)
    {
        Paging.Validate(page, pageSize);
        q = string.IsNullOrWhiteSpace(q) ? null : q.Trim();
        if (q is { Length: > MaxSearchLength })
        {
            throw RegistrationSupport.Invalid("q", $"Arama metni en fazla {MaxSearchLength} karakter olabilir.");
        }

        var query = access.Visible();
        if (isActive is { } active)
        {
            query = query.Where(c => c.IsActive == active);
        }
        if (q is not null)
        {
            // Türkçe harf duyarsız (D-034); VKN/TCKN yalnızca başlangıç eşleşmesi.
            query = search.Search(query, q);
        }

        var total = await query.CountAsync(cancellationToken);
        var items = await search.OrderByTitle(query)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .Select(c => new CustomerListItemDto(
                c.Id, c.Code, c.Title, c.City, c.PriceListId, c.PriceList != null ? c.PriceList.Name : null, c.IsActive))
            .ToListAsync(cancellationToken);
        return new PagedResult<CustomerListItemDto>(items, page, pageSize, total);
    }

    public async Task<CustomerDto> GetAsync(int id, CancellationToken cancellationToken = default)
    {
        var customer = await FindDtoAsync(id, cancellationToken) ?? throw new NotFoundException(NotFoundMessage);

        // KVKK: kişisel veriye erişim kaydı; değer yazılmaz.
        db.AuditLogs.Add(Audit(ViewedAction, id, null, null));
        await db.SaveChangesAsync(cancellationToken);
        return customer;
    }

    public async Task<CustomerDto> CreateAsync(CustomerInput input, CancellationToken cancellationToken = default)
    {
        var id = 0;
        // Tek işlem: denetim kaydı yazılamazsa müşteri de eklenmez.
        await db.ExecuteInTransactionAsync(async () =>
        {
            db.ClearTracking();
            var result = await registration.AddAsync(input, cancellationToken);
            id = result.Entity.Id;
            if (!result.Restored)
            {
                db.AuditLogs.Add(Audit(CreatedAction, id, null, CustomerSupport.Snapshot(result.Entity)));
                await db.SaveChangesAsync(cancellationToken);
            }
        }, cancellationToken);
        return await FindDtoAsync(id, cancellationToken) ?? throw new NotFoundException(NotFoundMessage);
    }

    public async Task<CustomerDto> UpdateAsync(int id, UpdateCustomerInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        input = input with
        {
            Title = input.Title?.Trim() ?? "",
            TaxNumber = CustomerSupport.Clean(input.TaxNumber),
            TaxOffice = CustomerSupport.Clean(input.TaxOffice),
            Phone = CustomerSupport.Clean(input.Phone),
            Email = CustomerSupport.Clean(input.Email),
            Address = CustomerSupport.Clean(input.Address),
            City = CustomerSupport.Clean(input.City),
        };
        await RegistrationSupport.ValidateAsync(updateValidator, input, cancellationToken);

        var customer = await LoadVisibleForWriteAsync(id, cancellationToken);
        await CustomerSupport.EnsureReferencesAsync(
            db, input.PriceListId, input.SalesRepUserId, cancellationToken, currentSalesRepUserId: customer.SalesRepUserId);

        // Okunan sürüm eskiyse (hiçbir alan değişmese bile) çakışma.
        if (!customer.RowVersion.AsSpan().SequenceEqual(input.RowVersion))
        {
            throw new ConflictException(RegistrationSupport.ConcurrencyMessage);
        }

        var oldValues = CustomerSupport.Snapshot(customer);
        db.Entry(customer).Property(c => c.RowVersion).OriginalValue = input.RowVersion;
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

        var audit = Audit(UpdatedAction, id, oldValues, CustomerSupport.Snapshot(customer));
        db.AuditLogs.Add(audit);
        await RegistrationSupport.SaveAsync(db, CustomerRegistrationService.DuplicateMessage, cancellationToken, customer, audit);
        return await FindDtoAsync(id, cancellationToken) ?? throw new NotFoundException(NotFoundMessage);
    }

    /// <summary>Soft delete (interceptor IsDeleted'a çevirir, D-022). Aktif bayi kullanıcısı varsa 409.</summary>
    public async Task DeleteAsync(int id, CancellationToken cancellationToken = default)
    {
        var customer = await LoadVisibleForWriteAsync(id, cancellationToken);
        if (await db.Users.AnyAsync(u => u.CustomerId == id && u.IsActive, cancellationToken))
        {
            throw new ConflictException(ActiveDealerUserMessage);
        }

        var audit = Audit(DeletedAction, id, CustomerSupport.Snapshot(customer), null);
        db.Customers.Remove(customer);
        db.AuditLogs.Add(audit);
        await RegistrationSupport.SaveAsync(db, CustomerRegistrationService.DuplicateMessage, cancellationToken, customer, audit);
    }

    private Task<CustomerDto?> FindDtoAsync(int id, CancellationToken cancellationToken) =>
        access.Visible()
            .Where(c => c.Id == id)
            .Select(c => new CustomerDto(
                c.Id, c.Code, c.Title, c.TaxNumber, c.TaxOffice, c.Phone, c.Email, c.Address, c.City,
                c.PriceListId, c.PriceList != null ? c.PriceList.Name : null,
                c.SalesRepUserId, c.SalesRep != null ? c.SalesRep.FullName : null,
                c.IsActive, c.RowVersion))
            .SingleOrDefaultAsync(cancellationToken);

    /// <summary>Görünürlük kapısından geçen müşteriyi izlenerek yükler; geçmezse 404 (varlık sızmaz).</summary>
    private async Task<Customer> LoadVisibleForWriteAsync(int id, CancellationToken cancellationToken)
    {
        if (!await access.CanSeeAsync(id, cancellationToken))
        {
            throw new NotFoundException(NotFoundMessage);
        }
        return await db.Customers.SingleOrDefaultAsync(c => c.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);
    }

    private AuditLog Audit(string action, int customerId, object? oldValues, object? newValues) => new()
    {
        UserId = currentUser.UserId,
        Action = action,
        Entity = nameof(Customer),
        EntityId = customerId.ToString(CultureInfo.InvariantCulture),
        OldValues = oldValues is null ? null : RegistrationSupport.ToAuditJson(oldValues),
        NewValues = newValues is null ? null : RegistrationSupport.ToAuditJson(newValues),
        Ip = currentUser.IpAddress,
    };
}
