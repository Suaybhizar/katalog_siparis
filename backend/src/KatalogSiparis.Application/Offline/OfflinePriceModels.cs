using System.Text.Json.Serialization;
using KatalogSiparis.Application.Common.Json;
using KatalogSiparis.Application.Pricing;

namespace KatalogSiparis.Application.Offline;

/// <summary>
/// Çevrimdışı kullanım için bir müşteri ve genel fiyattan ayrılan fiyatları (D-050).
/// Listede olmayan ürünün fiyatı genel fiyattır. Kişisel veri (vergi no, telefon, adres) taşınmaz.
/// </summary>
public sealed record OfflineCustomerDto(
    int Id,
    string Code,
    string Title,
    string? City,
    IReadOnlyList<OfflinePriceDto> Prices);

/// <summary>Öncelik kuralı sunucuda uygulanmış fiyat; kaynak yalnızca Special veya CustomerList olabilir.</summary>
public sealed record OfflinePriceDto(
    string Barcode,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal Price,
    PriceSource PriceSource);
