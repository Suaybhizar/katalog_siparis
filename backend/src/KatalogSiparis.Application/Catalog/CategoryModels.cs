using FluentValidation;

namespace KatalogSiparis.Application.Catalog;

/// <summary>Ekleme ve güncellemede ortak alanlar.</summary>
public interface ICategoryInput
{
    string Name { get; }
    int? ParentId { get; }
    int SortOrder { get; }
}

public sealed record CategoryInput(string Name, int? ParentId, int SortOrder = 0) : ICategoryInput;

/// <summary><see cref="RowVersion"/> okunan sürüm (eşzamanlılık).</summary>
public sealed record UpdateCategoryInput(string Name, int? ParentId, int SortOrder, byte[] RowVersion) : ICategoryInput;

internal sealed class CategoryRules : AbstractValidator<ICategoryInput>
{
    public const int MaxSortOrder = 10_000;

    /// <summary>Excel aktarımında "Üst &gt; Alt" ayracı olduğu için adda kullanılamaz.</summary>
    public const char PathSeparator = '>';

    public CategoryRules()
    {
        RuleFor(c => c.Name)
            .NotEmpty().WithMessage("Kategori adı zorunludur.")
            .MaximumLength(CatalogNames.MaxLength)
            .WithMessage($"Kategori adı en fazla {CatalogNames.MaxLength} karakter olabilir.")
            .Must(name => name is null || !name.Contains(PathSeparator))
            .WithMessage($"Kategori adında '{PathSeparator}' karakteri kullanılamaz.");
        RuleFor(c => c.SortOrder).InclusiveBetween(0, MaxSortOrder)
            .WithMessage($"Sıra numarası 0 ile {MaxSortOrder} arasında olmalıdır.");
    }
}

internal sealed class CategoryInputValidator : AbstractValidator<CategoryInput>
{
    public CategoryInputValidator() => Include(new CategoryRules());
}

internal sealed class UpdateCategoryInputValidator : AbstractValidator<UpdateCategoryInput>
{
    public UpdateCategoryInputValidator()
    {
        Include(new CategoryRules());
        RuleFor(c => c.RowVersion).NotEmpty().WithMessage("Kayıt sürümü (rowVersion) zorunludur.");
    }
}
