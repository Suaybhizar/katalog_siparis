using System.Text.Json.Serialization;
using FluentValidation;
using KatalogSiparis.Application.Common.Json;

namespace KatalogSiparis.Application.Pricing;

/// <summary>
/// Müşteriye özel ürün fiyatı (KDV hariç). Fallback*: özel fiyat olmasaydı müşterinin göreceği fiyat ve kaynağı
/// ("CustomerList", "DefaultList", "Base"). Tutarlar metin (D-030).
/// </summary>
public sealed record CustomerPriceDto(
    int ProductId,
    string Barcode,
    string ProductName,
    string BrandName,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal Price,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal FallbackPrice,
    string FallbackSource);

public sealed record CustomerPriceInput(
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal Price);

internal sealed class CustomerPriceInputValidator : AbstractValidator<CustomerPriceInput>
{
    public CustomerPriceInputValidator() => RuleFor(p => p.Price).MustBeValidPrice();
}
