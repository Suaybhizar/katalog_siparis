using System.Text.Json.Serialization;
using FluentValidation;
using KatalogSiparis.Application.Common.Json;
using KatalogSiparis.Domain.Common;

namespace KatalogSiparis.Application.Products;

/// <summary>Ekleme ve güncellemede ortak alanlar; kuralları tek yerde. Fiyat KDV hariçtir.</summary>
public interface IProductFields
{
    string Name { get; }
    int BrandId { get; }
    int CategoryId { get; }
    string Unit { get; }
    int PackSize { get; }
    decimal VatRate { get; }
    decimal BasePrice { get; }
    bool IsActive { get; }
}

/// <summary>
/// Ürün ekleme girdisi. Yalnızca izinli alanlar (mass assignment yok); görsel dosya adı sunucuda belirlenir.
/// </summary>
public sealed record ProductInput(
    string Barcode,
    string Name,
    int BrandId,
    int CategoryId,
    string Unit,
    int PackSize,
    decimal VatRate,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal BasePrice,
    bool IsActive = true) : IProductFields;

/// <summary>
/// Ürün güncelleme. Barkod değişmez: ürünün kimliği ve görsel dosyasının adıdır. <see cref="RowVersion"/> okunan sürüm.
/// </summary>
public sealed record UpdateProductInput(
    string Name,
    int BrandId,
    int CategoryId,
    string Unit,
    int PackSize,
    decimal VatRate,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal BasePrice,
    bool IsActive,
    byte[] RowVersion) : IProductFields;

internal sealed class ProductFieldRules : AbstractValidator<IProductFields>
{
    public ProductFieldRules()
    {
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
            // Üst sınır olmadan sipariş toplamı veritabanı sütununa sığmayabilir.
            .LessThanOrEqualTo(Pricing.PriceRules.MaxPrice).WithMessage("Fiyat en fazla 1.000.000 olabilir.")
            .PrecisionScale(18, 2, ignoreTrailingZeros: true).WithMessage("Fiyat en fazla 2 ondalık hane içerebilir.");
    }
}

internal sealed class ProductInputValidator : AbstractValidator<ProductInput>
{
    public const string CheckDigitMessage = "Barkodun kontrol hanesi hatalı; barkodu kontrol edin.";

    public ProductInputValidator()
    {
        RuleFor(p => p.Barcode)
            .NotEmpty().WithMessage("Barkod zorunludur.")
            .MaximumLength(32).WithMessage("Barkod en fazla 32 karakter olabilir.")
            .Matches("^[0-9]+$").WithMessage("Barkod yalnızca rakamlardan oluşmalıdır.")
            // 13 hane EAN-13 sayılır (D-023). Diğer uzunluklar (EAN-8, koli kodu, iç kod) olduğu gibi kabul edilir.
            .Must(b => b is not { Length: 13 } || !b.All(char.IsAsciiDigit) || Ean13.IsValid(b)).WithMessage(CheckDigitMessage);
        Include(new ProductFieldRules());
    }
}

internal sealed class UpdateProductInputValidator : AbstractValidator<UpdateProductInput>
{
    public UpdateProductInputValidator()
    {
        Include(new ProductFieldRules());
        RuleFor(p => p.RowVersion).NotEmpty().WithMessage("Kayıt sürümü (rowVersion) zorunludur.");
    }
}
