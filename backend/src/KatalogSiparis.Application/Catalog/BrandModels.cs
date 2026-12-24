using FluentValidation;

namespace KatalogSiparis.Application.Catalog;

public sealed record BrandInput(string Name);

/// <summary><see cref="RowVersion"/> okunan sürüm (eşzamanlılık).</summary>
public sealed record UpdateBrandInput(string Name, byte[] RowVersion);

/// <summary>Marka ve kategori adlarında ortak kurallar.</summary>
internal static class CatalogNames
{
    public const int MaxLength = 100;

    /// <summary>Baştaki/sondaki boşlukları atar, ardışık boşlukları teke indirir.</summary>
    public static string Normalize(string? name) =>
        string.Join(' ', (name ?? "").Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries));

    /// <summary>
    /// Karşılaştırma anahtarı: büyük/küçük harf ve fazla boşluk duyarsız; I, İ, ı ve i aynı sayılır. Veritabanı
    /// harmanlaması tek başına yetmez: "KATEGORİ"/"Kategori" veya "BIOXCIN"/"Bioxcin" çiftlerinden biri ayrı kalır.
    /// </summary>
    public static string Key(string? name) =>
        Normalize(name).Replace('I', 'i').Replace('İ', 'i').Replace('ı', 'i').ToLowerInvariant();
}

internal sealed class BrandInputValidator : AbstractValidator<BrandInput>
{
    public BrandInputValidator() => RuleFor(b => b.Name).MustBeValidBrandName();
}

internal sealed class UpdateBrandInputValidator : AbstractValidator<UpdateBrandInput>
{
    public UpdateBrandInputValidator()
    {
        RuleFor(b => b.Name).MustBeValidBrandName();
        RuleFor(b => b.RowVersion).NotEmpty().WithMessage("Kayıt sürümü (rowVersion) zorunludur.");
    }
}

internal static class BrandRules
{
    public static IRuleBuilderOptions<T, string> MustBeValidBrandName<T>(this IRuleBuilder<T, string> rule) =>
        rule.NotEmpty().WithMessage("Marka adı zorunludur.")
            .MaximumLength(CatalogNames.MaxLength)
            .WithMessage($"Marka adı en fazla {CatalogNames.MaxLength} karakter olabilir.");
}
