using System.Globalization;
using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Catalog;

/// <summary>Marka ekleme, güncelleme ve silme (yetki API'de: yalnızca admin). Okuma <see cref="CatalogQueryService"/>'te.</summary>
public sealed class BrandService(
    IAppDbContext db,
    IValidator<BrandInput> createValidator,
    IValidator<UpdateBrandInput> updateValidator,
    ICurrentUser currentUser)
{
    public const string NotFoundMessage = "Marka bulunamadı.";
    public const string DuplicateNameMessage = "Bu adla bir marka zaten var.";

    public const string CreatedAction = "Marka eklendi";
    public const string UpdatedAction = "Marka güncellendi";
    public const string DeletedAction = "Marka silindi";

    public static string InUseMessage(int productCount) =>
        $"Bu marka {productCount} üründe kullanılıyor; silinmiş ürünler de sayılır.";

    public async Task<BrandDto> CreateAsync(BrandInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        input = input with { Name = CatalogNames.Normalize(input.Name) };
        await RegistrationSupport.ValidateAsync(createValidator, input, cancellationToken);
        await EnsureNameFreeAsync(input.Name, null, cancellationToken);

        var brand = new Brand { Name = input.Name };
        await db.ExecuteInTransactionAsync(async () =>
        {
            db.Brands.Add(brand);
            await SaveAsync(cancellationToken, brand);

            var audit = Audit(CreatedAction, brand.Id, null, Snapshot(brand));
            db.AuditLogs.Add(audit);
            await SaveAsync(cancellationToken, audit);
        }, cancellationToken);
        return ToDto(brand);
    }

    /// <summary>Okunan sürüm eskiyse 409.</summary>
    public async Task<BrandDto> UpdateAsync(int id, UpdateBrandInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        input = input with { Name = CatalogNames.Normalize(input.Name) };
        await RegistrationSupport.ValidateAsync(updateValidator, input, cancellationToken);

        var brand = await FindAsync(id, cancellationToken);
        // Okunan sürüm eskiyse (hiçbir alan değişmese bile) çakışma.
        if (!brand.RowVersion.AsSpan().SequenceEqual(input.RowVersion))
        {
            throw new ConflictException(RegistrationSupport.ConcurrencyMessage);
        }
        await EnsureNameFreeAsync(input.Name, id, cancellationToken);

        var oldValues = Snapshot(brand);
        db.Entry(brand).Property(b => b.RowVersion).OriginalValue = input.RowVersion;
        brand.Name = input.Name;
        if (db.Entry(brand).State != EntityState.Unchanged)
        {
            var audit = Audit(UpdatedAction, id, oldValues, Snapshot(brand));
            db.AuditLogs.Add(audit);
            await SaveAsync(cancellationToken, brand, audit);
        }
        return ToDto(brand);
    }

    /// <summary>Hard delete. Markayı kullanan ürün (silinmişler dahil, geri getirilebilirler) varsa 409.</summary>
    public async Task DeleteAsync(int id, CancellationToken cancellationToken = default)
    {
        var brand = await FindAsync(id, cancellationToken);
        var productCount = await CountProductsAsync(id, cancellationToken);
        if (productCount > 0)
        {
            throw new ConflictException(InUseMessage(productCount));
        }

        var audit = Audit(DeletedAction, id, Snapshot(brand), null);
        db.Brands.Remove(brand);
        db.AuditLogs.Add(audit);
        try
        {
            await SaveAsync(cancellationToken, brand, audit);
        }
        catch (DbUpdateException ex)
        {
            // Sayımdan sonra araya ürün girdiyse yabancı anahtar ihlali.
            db.Entry(brand).State = EntityState.Detached;
            db.Entry(audit).State = EntityState.Detached;
            productCount = await CountProductsAsync(id, cancellationToken);
            if (productCount == 0)
            {
                throw; // Başka bir veritabanı hatası.
            }
            throw new ConflictException(InUseMessage(productCount), ex);
        }
    }

    private async Task<Brand> FindAsync(int id, CancellationToken cancellationToken) =>
        await db.Brands.SingleOrDefaultAsync(b => b.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);

    private Task<int> CountProductsAsync(int id, CancellationToken cancellationToken) =>
        db.Products.IgnoreQueryFilters().CountAsync(p => p.BrandId == id, cancellationToken);

    private async Task EnsureNameFreeAsync(string name, int? exceptId, CancellationToken cancellationToken)
    {
        // Marka sayısı az: adlar okunur, Türkçe harf kuralı bellekte uygulanır. İndeks son güvenlik ağıdır.
        var key = CatalogNames.Key(name);
        var others = await db.Brands.Where(b => b.Id != exceptId).Select(b => b.Name).ToListAsync(cancellationToken);
        if (others.Exists(other => CatalogNames.Key(other) == key))
        {
            throw new ConflictException(DuplicateNameMessage);
        }
    }

    private Task SaveAsync(CancellationToken cancellationToken, params object[] tracked) =>
        RegistrationSupport.SaveAsync(db, DuplicateNameMessage, cancellationToken, tracked);

    private static BrandDto ToDto(Brand b) => new(b.Id, b.Name, b.RowVersion);

    private static object Snapshot(Brand b) => new { b.Name };

    private AuditLog Audit(string action, int id, object? oldValues, object? newValues) => new()
    {
        UserId = currentUser.UserId,
        Action = action,
        Entity = nameof(Brand),
        EntityId = id.ToString(CultureInfo.InvariantCulture),
        OldValues = oldValues is null ? null : RegistrationSupport.ToAuditJson(oldValues),
        NewValues = newValues is null ? null : RegistrationSupport.ToAuditJson(newValues),
        Ip = currentUser.IpAddress,
    };
}
