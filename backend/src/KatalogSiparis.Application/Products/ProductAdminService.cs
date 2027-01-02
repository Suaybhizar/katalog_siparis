using System.Globalization;
using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Products;

/// <summary>Barkoda göre yazmanın sonucu (Excel aktarımı).</summary>
public enum ProductUpsertOutcome
{
    Added = 1,
    Updated = 2,
    Restored = 3,
}

/// <summary>
/// Ürün güncelleme ve silme (yetki API'de: yalnızca admin). Yönetim ekranı ve Excel aktarımı aynı kuralları kullanır;
/// ekleme ve geri getirme <see cref="ProductRegistrationService"/>'tedir (D-024).
/// </summary>
public sealed class ProductAdminService(
    IAppDbContext db,
    ProductRegistrationService registration,
    IValidator<ProductInput> createValidator,
    IValidator<UpdateProductInput> updateValidator,
    ICurrentUser currentUser)
{
    public const string NotFoundMessage = "Ürün bulunamadı.";
    public const string CreatedAction = "Ürün eklendi";
    public const string UpdatedAction = "Ürün güncellendi";
    public const string DeletedAction = "Ürün silindi";

    /// <summary>Yeni ürünü ekler veya silinmiş ürünü geri getirir (D-024); aktif barkod 409. İkisi de denetim kaydına yazılır.</summary>
    public async Task<RegistrationResult<Product>> CreateAsync(ProductInput input, CancellationToken cancellationToken = default)
    {
        RegistrationResult<Product>? result = null;
        // Tek işlem: denetim kaydı yazılamazsa ürün de eklenmez.
        await db.ExecuteInTransactionAsync(async () =>
        {
            db.ClearTracking();
            result = await registration.AddAsync(input, cancellationToken);
            if (!result.Restored)
            {
                var product = result.Entity;
                db.AuditLogs.Add(Audit(CreatedAction, product.Id, null, ProductRegistrationService.Snapshot(product)));
                await db.SaveChangesAsync(cancellationToken);
            }
        }, cancellationToken);
        return result!;
    }

    /// <summary>Barkod değişmez. Okunan sürüm eskiyse 409.</summary>
    public async Task UpdateAsync(int id, UpdateProductInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        input = input with { Name = input.Name?.Trim() ?? "", Unit = input.Unit?.Trim() ?? "" };
        await RegistrationSupport.ValidateAsync(updateValidator, input, cancellationToken);

        var product = await db.Products.SingleOrDefaultAsync(p => p.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);
        await registration.EnsureReferencesAsync(input, cancellationToken);

        // Okunan sürüm eskiyse (hiçbir alan değişmese bile) çakışma.
        if (!product.RowVersion.AsSpan().SequenceEqual(input.RowVersion))
        {
            throw new ConflictException(RegistrationSupport.ConcurrencyMessage);
        }
        db.Entry(product).Property(p => p.RowVersion).OriginalValue = input.RowVersion;
        await ApplyAsync(product, input, cancellationToken);
    }

    /// <summary>Soft delete (interceptor IsDeleted'a çevirir, D-022). Fiyatları gizlenir, geçmiş siparişler etkilenmez.</summary>
    public async Task DeleteAsync(int id, CancellationToken cancellationToken = default)
    {
        var product = await db.Products.SingleOrDefaultAsync(p => p.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);

        var audit = Audit(DeletedAction, id, ProductRegistrationService.Snapshot(product), null);
        db.Products.Remove(product);
        db.AuditLogs.Add(audit);
        await RegistrationSupport.SaveAsync(db, RegistrationSupport.ConcurrencyMessage, cancellationToken, product, audit);
    }

    /// <summary>
    /// Barkod aktif bir üründe varsa onu günceller, yoksa ekler, silinmişse geri getirir. Güncellemede ürünün
    /// aktifliği korunur: Excel'de böyle bir sütun yok, pasif ürün aktarımla kendiliğinden satışa çıkmamalı.
    /// </summary>
    public async Task<ProductUpsertOutcome> UpsertAsync(ProductInput input, CancellationToken cancellationToken = default)
    {
        input = ProductRegistrationService.Normalize(input);
        await RegistrationSupport.ValidateAsync(createValidator, input, cancellationToken);

        var product = await db.Products.SingleOrDefaultAsync(p => p.Barcode == input.Barcode, cancellationToken);
        if (product is null)
        {
            var added = await CreateAsync(input, cancellationToken);
            return added.Restored ? ProductUpsertOutcome.Restored : ProductUpsertOutcome.Added;
        }

        await registration.EnsureReferencesAsync(input, cancellationToken);
        await ApplyAsync(product, input with { IsActive = product.IsActive }, cancellationToken);
        return ProductUpsertOutcome.Updated;
    }

    private async Task ApplyAsync(Product product, IProductFields input, CancellationToken cancellationToken)
    {
        var oldValues = RegistrationSupport.ToAuditJson(ProductRegistrationService.Snapshot(product));
        ProductRegistrationService.Apply(product, input);
        if (db.Entry(product).State == EntityState.Unchanged)
        {
            return; // Değişiklik yok: denetim kaydı kalabalıklaşmasın.
        }

        var audit = Audit(UpdatedAction, product.Id, null, ProductRegistrationService.Snapshot(product));
        audit.OldValues = oldValues;
        db.AuditLogs.Add(audit);
        await RegistrationSupport.SaveAsync(db, RegistrationSupport.ConcurrencyMessage, cancellationToken, product, audit);
    }

    private AuditLog Audit(string action, int productId, object? oldValues, object? newValues) => new()
    {
        UserId = currentUser.UserId,
        Action = action,
        Entity = nameof(Product),
        EntityId = productId.ToString(CultureInfo.InvariantCulture),
        OldValues = oldValues is null ? null : RegistrationSupport.ToAuditJson(oldValues),
        NewValues = newValues is null ? null : RegistrationSupport.ToAuditJson(newValues),
        Ip = currentUser.IpAddress,
    };
}
