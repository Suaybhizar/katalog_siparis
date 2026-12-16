using FluentValidation;

namespace KatalogSiparis.Application.Products;

/// <summary>
/// Ürün ekleme girdisi. Yalnızca izinli alanlar (mass assignment yok); görsel dosya adı sunucuda belirlenir.
/// Fiyat KDV hariçtir.
/// </summary>
public sealed record ProductInput(
    string Barcode,
    string Name,
    int BrandId,
    int CategoryId,
    string Unit,
    int PackSize,
    decimal VatRate,
    decimal BasePrice,
    bool IsActive = true);

internal sealed class ProductInputValidator : AbstractValidator<ProductInput>
{
    public ProductInputValidator()
    {
        RuleFor(p => p.Barcode)
            .NotEmpty().WithMessage("Barkod zorunludur.")
            .MaximumLength(32).WithMessage("Barkod en fazla 32 karakter olabilir.")
            .Matches("^[0-9]+$").WithMessage("Barkod yalnızca rakamlardan oluşmalıdır.");
        RuleFor(p => p.Name)
            .NotEmpty().WithMessage("Ürün adı zorunludur.")
            .MaximumLength(200).WithMessage("Ürün adı en fazla 200 karakter olabilir.");
        RuleFor(p => p.BrandId).GreaterThan(0).WithMessage("Marka seçilmelidir.");
        RuleFor(p => p.CategoryId).GreaterThan(0).WithMessage("Kategori seçilmelidir.");
        RuleFor(p => p.Unit)
            .NotEmpty().WithMessage("Birim zorunludur.")
            .MaximumLength(20).WithMessage("Birim en fazla 20 karakter olabilir.");
        RuleFor(p => p.PackSize).GreaterThanOrEqualTo(1).WithMessage("Koli içi adet en az 1 olmalıdır.");
        RuleFor(p => p.VatRate)
            .InclusiveBetween(0m, 100m).WithMessage("KDV oranı 0 ile 100 arasında olmalıdır.")
            .PrecisionScale(5, 2, ignoreTrailingZeros: true).WithMessage("KDV oranı en fazla 2 ondalık hane içerebilir.");
        RuleFor(p => p.BasePrice)
            .GreaterThanOrEqualTo(0m).WithMessage("Fiyat negatif olamaz.")
            .PrecisionScale(18, 2, ignoreTrailingZeros: true).WithMessage("Fiyat en fazla 2 ondalık hane içerebilir.");
    }
}
