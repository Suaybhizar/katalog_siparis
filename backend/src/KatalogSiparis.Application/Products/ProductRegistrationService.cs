using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Products;

/// <summary>
/// Ürün eklemenin tek kapısı (API ve Faz 6 Excel aktarımı). Barkod benzersizdir:
/// aktif ürün varsa 409, silinmiş ürün varsa yeni kayıt açılmaz, eski kayıt girdiyle güncellenip geri getirilir (D-024).
/// </summary>
public sealed class ProductRegistrationService(
    IAppDbContext db,
    IValidator<ProductInput> validator,
    ICurrentUser currentUser)
{
    public const string DuplicateMessage = "Bu barkodla kayıtlı bir ürün zaten var.";

    public async Task<RegistrationResult<Product>> AddAsync(ProductInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        input = Normalize(input);
        await RegistrationSupport.ValidateAsync(validator, input, cancellationToken);

        await EnsureReferencesAsync(input, cancellationToken);

        var existing = await db.Products
            .IgnoreQueryFilters()
            .SingleOrDefaultAsync(p => p.Barcode == input.Barcode, cancellationToken);

        if (existing is { IsDeleted: false })
        {
            throw new ConflictException(DuplicateMessage);
        }

        if (existing is not null)
        {
            return await RestoreAsync(existing, input, cancellationToken);
        }

        var product = new Product
        {
            Barcode = input.Barcode,
            Name = input.Name,
            Unit = input.Unit,
        };
        Apply(product, input);
        db.Products.Add(product);
        await RegistrationSupport.SaveAsync(db, DuplicateMessage, cancellationToken, product);
        return new(product, Restored: false);
    }

    internal static ProductInput Normalize(ProductInput input) => input with
    {
        Barcode = input.Barcode?.Trim() ?? "",
        Name = input.Name?.Trim() ?? "",
        Unit = input.Unit?.Trim() ?? "",
    };

    /// <summary>Marka ve kategori var mı? Yoksa ilgili alan için 400.</summary>
    internal async Task EnsureReferencesAsync(IProductFields input, CancellationToken cancellationToken)
    {
        if (!await db.Brands.AnyAsync(b => b.Id == input.BrandId, cancellationToken))
        {
            throw RegistrationSupport.Invalid(nameof(input.BrandId), "Seçilen marka bulunamadı.");
        }
        if (!await db.Categories.AnyAsync(c => c.Id == input.CategoryId, cancellationToken))
        {
            throw RegistrationSupport.Invalid(nameof(input.CategoryId), "Seçilen kategori bulunamadı.");
        }
    }

    private async Task<RegistrationResult<Product>> RestoreAsync(
        Product product, ProductInput input, CancellationToken cancellationToken)
    {
        var oldValues = Snapshot(product);

        product.IsDeleted = false;
        product.DeletedAt = null;
        Apply(product, input);

        // Ürünle birlikte gizlenen fiyatlar silinmedi; geri gelir ve denetim kaydına sayıları yazılır.
        var priceListPrices = await db.PriceListItems.IgnoreQueryFilters()
            .CountAsync(i => i.ProductId == product.Id, cancellationToken);
        var customerPrices = await db.CustomerProductPrices.IgnoreQueryFilters()
            .CountAsync(c => c.ProductId == product.Id && !c.Customer!.IsDeleted, cancellationToken);

        var audit = RegistrationSupport.RestoredAudit(currentUser, nameof(Product), product.Id, oldValues,
            new { Values = Snapshot(product), RestoredPriceListPrices = priceListPrices, RestoredCustomerPrices = customerPrices });
        db.AuditLogs.Add(audit);

        await RegistrationSupport.SaveAsync(db, DuplicateMessage, cancellationToken, product, audit);
        return new(product, Restored: true);
    }

    internal static void Apply(Product product, IProductFields input)
    {
        product.Name = input.Name;
        product.BrandId = input.BrandId;
        product.CategoryId = input.CategoryId;
        product.Unit = input.Unit;
        product.PackSize = input.PackSize;
        product.VatRate = input.VatRate;
        product.BasePrice = input.BasePrice;
        product.IsActive = input.IsActive;
    }

    internal static object Snapshot(Product p) => new
    {
        p.Barcode, p.Name, p.BrandId, p.CategoryId, p.Unit, p.PackSize, p.VatRate, p.BasePrice, p.IsActive, p.IsDeleted, p.DeletedAt,
    };
}
