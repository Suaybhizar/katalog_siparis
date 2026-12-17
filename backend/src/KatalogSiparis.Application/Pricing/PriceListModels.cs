using System.Text.Json.Serialization;
using FluentValidation;
using KatalogSiparis.Application.Common.Json;

namespace KatalogSiparis.Application.Pricing;

/// <summary>Fiyat listesi. Kalem ve müşteri sayıları silinmemiş kayıtlar içindir. Tarihler UTC.</summary>
public sealed record PriceListDto(
    int Id,
    string Name,
    bool IsDefault,
    DateTime? ValidFrom,
    DateTime? ValidTo,
    bool IsCurrentlyValid,
    int ItemCount,
    int CustomerCount,
    byte[] RowVersion);

/// <summary>Ekleme ve güncellemede ortak alanlar.</summary>
public interface IPriceListInput
{
    string Name { get; }
    DateTimeOffset? ValidFrom { get; }
    DateTimeOffset? ValidTo { get; }
}

public sealed record PriceListInput(
    string Name,
    bool IsDefault = false,
    DateTimeOffset? ValidFrom = null,
    DateTimeOffset? ValidTo = null) : IPriceListInput;

/// <summary><see cref="RowVersion"/> okunan sürüm (eşzamanlılık).</summary>
public sealed record UpdatePriceListInput(
    string Name,
    bool IsDefault,
    DateTimeOffset? ValidFrom,
    DateTimeOffset? ValidTo,
    byte[] RowVersion) : IPriceListInput;

/// <summary>Listedeki ürün fiyatı (KDV hariç). Tutarlar metin ("89.90", D-030).</summary>
public sealed record PriceListItemDto(
    int ProductId,
    string Barcode,
    string ProductName,
    string BrandName,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal BasePrice,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal Price);

public sealed record PriceListItemInput(
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal Price);

internal sealed class PriceListRules : AbstractValidator<IPriceListInput>
{
    public PriceListRules()
    {
        RuleFor(p => p.Name)
            .NotEmpty().WithMessage("Fiyat listesi adı zorunludur.")
            .MaximumLength(100).WithMessage("Fiyat listesi adı en fazla 100 karakter olabilir.");
        RuleFor(p => p.ValidTo)
            .Must((p, to) => p.ValidFrom!.Value < to!.Value)
            .WithMessage("Başlangıç tarihi bitişten önce olmalıdır.")
            .When(p => p.ValidFrom is not null && p.ValidTo is not null);
    }
}

internal sealed class PriceListInputValidator : AbstractValidator<PriceListInput>
{
    public PriceListInputValidator() => Include(new PriceListRules());
}

internal sealed class UpdatePriceListInputValidator : AbstractValidator<UpdatePriceListInput>
{
    public UpdatePriceListInputValidator()
    {
        Include(new PriceListRules());
        RuleFor(p => p.RowVersion).NotEmpty().WithMessage("Kayıt sürümü (rowVersion) zorunludur.");
    }
}

internal sealed class PriceListItemInputValidator : AbstractValidator<PriceListItemInput>
{
    public PriceListItemInputValidator() => RuleFor(p => p.Price).MustBeValidPrice();
}

/// <summary>Liste kalemi ve müşteriye özel fiyat için ortak fiyat kuralı: 0 &lt; fiyat &lt;= 1.000.000, en fazla 2 ondalık.</summary>
internal static class PriceRules
{
    public const decimal MaxPrice = 1_000_000m;

    public static IRuleBuilderOptions<T, decimal> MustBeValidPrice<T>(this IRuleBuilder<T, decimal> rule) =>
        rule.GreaterThan(0).WithMessage("Fiyat sıfırdan büyük olmalıdır.")
            .LessThanOrEqualTo(MaxPrice).WithMessage("Fiyat en fazla 1.000.000 olabilir.")
            .Must(price => decimal.Round(price, 2) == price).WithMessage("Fiyat en fazla 2 ondalık basamak olabilir.");
}
