using System.Globalization;
using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Catalog;

/// <summary>Kategori ekleme, güncelleme ve silme (yetki API'de: yalnızca admin). Okuma <see cref="CatalogQueryService"/>'te.</summary>
public sealed class CategoryService(
    IAppDbContext db,
    IValidator<CategoryInput> createValidator,
    IValidator<UpdateCategoryInput> updateValidator,
    ICurrentUser currentUser)
{
    public const string NotFoundMessage = "Kategori bulunamadı.";
    public const string DuplicateNameMessage = "Bu üst kategori altında bu adla bir kategori zaten var.";
    public const string ParentNotFoundMessage = "Üst kategori bulunamadı.";
    public const string OwnDescendantMessage = "Kategori kendi altına taşınamaz.";

    public const string CreatedAction = "Kategori eklendi";
    public const string UpdatedAction = "Kategori güncellendi";
    public const string DeletedAction = "Kategori silindi";

    public static string InUseMessage(int productCount) =>
        $"Bu kategori {productCount} üründe kullanılıyor; silinmiş ürünler de sayılır.";

    public static string HasChildrenMessage(int childCount) =>
        $"Bu kategorinin {childCount} alt kategorisi var; önce onları silin veya taşıyın.";

    public async Task<CategoryDto> CreateAsync(CategoryInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        input = input with { Name = CatalogNames.Normalize(input.Name) };
        await RegistrationSupport.ValidateAsync(createValidator, input, cancellationToken);
        await EnsureParentExistsAsync(input.ParentId, cancellationToken);
        await EnsureNameFreeAsync(input.Name, input.ParentId, null, cancellationToken);

        var category = new Category { Name = input.Name, ParentId = input.ParentId, SortOrder = input.SortOrder };
        await db.ExecuteInTransactionAsync(async () =>
        {
            db.Categories.Add(category);
            await SaveAsync(cancellationToken, category);

            var audit = Audit(CreatedAction, category.Id, null, Snapshot(category));
            db.AuditLogs.Add(audit);
            await SaveAsync(cancellationToken, audit);
        }, cancellationToken);
        return ToDto(category);
    }

    /// <summary>Okunan sürüm eskiyse 409. Kategori kendisinin veya alt kategorisinin altına taşınamaz.</summary>
    public async Task<CategoryDto> UpdateAsync(int id, UpdateCategoryInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        input = input with { Name = CatalogNames.Normalize(input.Name) };
        await RegistrationSupport.ValidateAsync(updateValidator, input, cancellationToken);

        var category = await FindAsync(id, cancellationToken);
        await EnsureParentExistsAsync(input.ParentId, cancellationToken);
        if (input.ParentId is { } parentId
            && (await CategoryTree.WithDescendantsAsync(db, id, cancellationToken)).Contains(parentId))
        {
            throw RegistrationSupport.Invalid(nameof(input.ParentId), OwnDescendantMessage);
        }
        // Okunan sürüm eskiyse (hiçbir alan değişmese bile) çakışma.
        if (!category.RowVersion.AsSpan().SequenceEqual(input.RowVersion))
        {
            throw new ConflictException(RegistrationSupport.ConcurrencyMessage);
        }
        await EnsureNameFreeAsync(input.Name, input.ParentId, id, cancellationToken);

        var oldValues = Snapshot(category);
        db.Entry(category).Property(c => c.RowVersion).OriginalValue = input.RowVersion;
        category.Name = input.Name;
        category.ParentId = input.ParentId;
        category.SortOrder = input.SortOrder;
        if (db.Entry(category).State != EntityState.Unchanged)
        {
            var audit = Audit(UpdatedAction, id, oldValues, Snapshot(category));
            db.AuditLogs.Add(audit);
            await SaveAsync(cancellationToken, category, audit);
        }
        return ToDto(category);
    }

    /// <summary>Hard delete. Ürünü (silinmişler dahil) veya alt kategorisi olan kategori silinemez (409).</summary>
    public async Task DeleteAsync(int id, CancellationToken cancellationToken = default)
    {
        var category = await FindAsync(id, cancellationToken);
        await EnsureUnusedAsync(id, null, cancellationToken);

        var audit = Audit(DeletedAction, id, Snapshot(category), null);
        db.Categories.Remove(category);
        db.AuditLogs.Add(audit);
        try
        {
            await SaveAsync(cancellationToken, category, audit);
        }
        catch (DbUpdateException ex)
        {
            // Kontrolden sonra araya ürün veya alt kategori girdiyse yabancı anahtar ihlali.
            db.Entry(category).State = EntityState.Detached;
            db.Entry(audit).State = EntityState.Detached;
            await EnsureUnusedAsync(id, ex, cancellationToken);
            throw; // Başka bir veritabanı hatası.
        }
    }

    private async Task<Category> FindAsync(int id, CancellationToken cancellationToken) =>
        await db.Categories.SingleOrDefaultAsync(c => c.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);

    private async Task EnsureUnusedAsync(int id, Exception? cause, CancellationToken cancellationToken)
    {
        var productCount = await db.Products.IgnoreQueryFilters().CountAsync(p => p.CategoryId == id, cancellationToken);
        var childCount = await db.Categories.CountAsync(c => c.ParentId == id, cancellationToken);
        var message = productCount > 0 ? InUseMessage(productCount)
            : childCount > 0 ? HasChildrenMessage(childCount)
            : null;
        if (message is not null)
        {
            throw cause is null ? new ConflictException(message) : new ConflictException(message, cause);
        }
    }

    private async Task EnsureParentExistsAsync(int? parentId, CancellationToken cancellationToken)
    {
        if (parentId is { } id && !await db.Categories.AnyAsync(c => c.Id == id, cancellationToken))
        {
            throw RegistrationSupport.Invalid(nameof(ICategoryInput.ParentId), ParentNotFoundMessage);
        }
    }

    private async Task EnsureNameFreeAsync(string name, int? parentId, int? exceptId, CancellationToken cancellationToken)
    {
        // Kardeş sayısı az: adlar okunur, Türkçe harf kuralı bellekte uygulanır. İndeks son güvenlik ağıdır.
        var key = CatalogNames.Key(name);
        var siblings = await db.Categories
            .Where(c => c.ParentId == parentId && c.Id != exceptId)
            .Select(c => c.Name)
            .ToListAsync(cancellationToken);
        if (siblings.Exists(sibling => CatalogNames.Key(sibling) == key))
        {
            throw new ConflictException(DuplicateNameMessage);
        }
    }

    private Task SaveAsync(CancellationToken cancellationToken, params object[] tracked) =>
        RegistrationSupport.SaveAsync(db, DuplicateNameMessage, cancellationToken, tracked);

    private static CategoryDto ToDto(Category c) => new(c.Id, c.Name, c.ParentId, c.SortOrder, c.RowVersion);

    private static object Snapshot(Category c) => new { c.Name, c.ParentId, c.SortOrder };

    private AuditLog Audit(string action, int id, object? oldValues, object? newValues) => new()
    {
        UserId = currentUser.UserId,
        Action = action,
        Entity = nameof(Category),
        EntityId = id.ToString(CultureInfo.InvariantCulture),
        OldValues = oldValues is null ? null : RegistrationSupport.ToAuditJson(oldValues),
        NewValues = newValues is null ? null : RegistrationSupport.ToAuditJson(newValues),
        Ip = currentUser.IpAddress,
    };
}
