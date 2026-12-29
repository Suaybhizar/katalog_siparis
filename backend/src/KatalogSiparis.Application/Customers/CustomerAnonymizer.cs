using System.Globalization;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Customers;

/// <summary>
/// Silinmiş müşterinin kişisel verisini kalıcı olarak kaldırır (KVKK, D-053). Yetki API'de (AdminOnly).
/// Siparişler ve tutarlar kalır; bağlı bayi kullanıcısı ve eski denetim kayıtlarındaki değerler de temizlenir.
/// Kapsam dışı: sipariş notlarındaki serbest metin ve daha önce alınmış yedekler.
/// </summary>
public sealed class CustomerAnonymizer(
    IAppDbContext db, ICustomerSearch search, IPasswordHasher passwordHasher, ICurrentUser currentUser, TimeProvider timeProvider)
{
    public const string AnonymizedAction = "Müşteri anonimleştirildi";
    public const string NotDeletedMessage = "Yalnızca silinmiş müşteri anonimleştirilebilir; önce müşteriyi silin.";
    public const string AlreadyAnonymizedMessage = "Bu müşteri zaten anonimleştirilmiş.";
    public const string RowVersionRequiredMessage = "Kayıt sürümü (rowVersion) zorunludur.";

    public static string AnonymousCode(int id) => string.Create(CultureInfo.InvariantCulture, $"ANON-{id}");

    public static string AnonymousTitle(int id) => string.Create(CultureInfo.InvariantCulture, $"Anonim müşteri #{id}");

    /// <summary>Silinmiş müşteriler, son silinen önce.</summary>
    public async Task<PagedResult<DeletedCustomerDto>> ListDeletedAsync(
        int page, int pageSize, string? q, CancellationToken cancellationToken = default)
    {
        Paging.Validate(page, pageSize);
        q = string.IsNullOrWhiteSpace(q) ? null : q.Trim();
        if (q is { Length: > CustomerService.MaxSearchLength })
        {
            throw RegistrationSupport.Invalid("q", $"Arama metni en fazla {CustomerService.MaxSearchLength} karakter olabilir.");
        }

        var query = db.Customers.IgnoreQueryFilters().AsNoTracking().Where(c => c.IsDeleted);
        if (q is not null)
        {
            query = search.Search(query, q);
        }
        var total = await query.CountAsync(cancellationToken);
        var items = await query
            .OrderByDescending(c => c.DeletedAt).ThenByDescending(c => c.Id)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .Select(c => new DeletedCustomerDto(c.Id, c.Code, c.Title, c.City, c.DeletedAt, c.AnonymizedAt, c.RowVersion))
            .ToListAsync(cancellationToken);
        // Veritabanından gelen tarih "Z" taşımaz.
        items = [.. items.Select(c => c with { DeletedAt = AsUtc(c.DeletedAt), AnonymizedAt = AsUtc(c.AnonymizedAt) })];
        return new PagedResult<DeletedCustomerDto>(items, page, pageSize, total);
    }

    public async Task AnonymizeAsync(int id, AnonymizeCustomerInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        if (input.RowVersion is not { Length: > 0 })
        {
            throw RegistrationSupport.Invalid(nameof(input.RowVersion), RowVersionRequiredMessage);
        }

        // Kimsenin bilmediği rastgele şifre; hesap ayrıca pasiftir.
        var unusablePassword = passwordHasher.Hash(Guid.NewGuid().ToString());
        await db.ExecuteInTransactionAsync(async () =>
        {
            db.ClearTracking();
            var customer = await db.Customers.IgnoreQueryFilters().SingleOrDefaultAsync(c => c.Id == id, cancellationToken)
                ?? throw new NotFoundException(CustomerService.NotFoundMessage);
            Guard(customer, input.RowVersion);
            if (await db.Users.AnyAsync(u => u.CustomerId == id && u.IsActive, cancellationToken))
            {
                throw new ConflictException(CustomerService.ActiveDealerUserMessage);
            }

            db.Entry(customer).Property(c => c.RowVersion).OriginalValue = input.RowVersion;
            customer.Anonymize(AnonymousCode(id), AnonymousTitle(id), timeProvider.GetUtcNow().UtcDateTime);

            var users = await db.Users.Where(u => u.CustomerId == id).ToListAsync(cancellationToken);
            foreach (var user in users)
            {
                user.Email = string.Create(CultureInfo.InvariantCulture, $"anonim-{user.Id}@anonim.invalid");
                user.FullName = string.Create(CultureInfo.InvariantCulture, $"Anonim kullanıcı #{user.Id}");
                user.PasswordHash = unusablePassword;
            }
            await RegistrationSupport.SaveAsync(db, CustomerRegistrationService.DuplicateMessage, cancellationToken, [customer, .. users]);

            var userIds = users.ConvertAll(u => u.Id);
            await db.RefreshTokens.Where(t => userIds.Contains(t.UserId)).ExecuteDeleteAsync(cancellationToken);

            // Eski kayıtlarda unvan ve şehir var; işlem, zaman ve yapan kalır, değerler gider.
            var entityId = id.ToString(CultureInfo.InvariantCulture);
            await db.AuditLogs.Where(a => a.Entity == nameof(Customer) && a.EntityId == entityId)
                .ExecuteUpdateAsync(s => s
                    .SetProperty(a => a.OldValues, (string?)null)
                    .SetProperty(a => a.NewValues, (string?)null), cancellationToken);
            await db.AuditLogs.Where(a => a.UserId != null && userIds.Contains(a.UserId.Value))
                .ExecuteUpdateAsync(s => s.SetProperty(a => a.Ip, (string?)null), cancellationToken);

            db.AuditLogs.Add(new AuditLog
            {
                UserId = currentUser.UserId,
                Action = AnonymizedAction,
                Entity = nameof(Customer),
                EntityId = entityId,
                Ip = currentUser.IpAddress,
            });
            await db.SaveChangesAsync(cancellationToken);
        }, cancellationToken);
    }

    private static void Guard(Customer customer, byte[] rowVersion)
    {
        if (!customer.IsDeleted)
        {
            throw new ConflictException(NotDeletedMessage);
        }
        if (customer.AnonymizedAt is not null)
        {
            throw new ConflictException(AlreadyAnonymizedMessage);
        }
        if (!customer.RowVersion.AsSpan().SequenceEqual(rowVersion))
        {
            throw new ConflictException(RegistrationSupport.ConcurrencyMessage);
        }
    }

    private static DateTime? AsUtc(DateTime? value) =>
        value is { } v ? DateTime.SpecifyKind(v, DateTimeKind.Utc) : null;
}
