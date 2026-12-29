using System.Text.Json.Serialization;
using KatalogSiparis.Application.Common.Json;

namespace KatalogSiparis.Application.Reports;

/// <summary>
/// Müşteri bazlı satış: KDV dahil tutara göre azalan ilk N müşteri. Toplamlar ve <see cref="CustomerCount"/>
/// listenin değil aralığın tamamınındır. İptaller hariç; tutarlar metin (D-030).
/// Müşteriden yalnızca kod ve unvan döner (KVKK).
/// </summary>
public sealed record CustomerSalesReportDto(
    DateOnly From,
    DateOnly To,
    IReadOnlyList<CustomerSalesDto> Customers,
    int CustomerCount,
    int TotalOrderCount,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal TotalExVat,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal TotalGrandTotal);

public sealed record CustomerSalesDto(
    int CustomerId,
    string Code,
    string Title,
    int OrderCount,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal SubtotalExVat,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal GrandTotal);

/// <summary>
/// En çok satan ilk N ürün. Tutar KDV hariç, iskonto düşülmüş. Toplamlar ve <see cref="ProductCount"/>
/// aralığın tamamınındır. Ad ürünün güncel adıdır.
/// </summary>
public sealed record TopProductsReportDto(
    DateOnly From,
    DateOnly To,
    IReadOnlyList<TopProductDto> Products,
    int ProductCount,
    long TotalQuantity,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal TotalExVat);

public sealed record TopProductDto(
    int ProductId,
    string Barcode,
    string Name,
    int OrderCount,
    long Quantity,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal TotalExVat);

public enum TopProductSort
{
    Amount,
    Quantity,
}

/// <summary>Bir müşterinin aralıktaki toplamı (SQL'de gruplanmış).</summary>
public readonly record struct CustomerSalesRow(int CustomerId, int OrderCount, decimal SubtotalExVat, decimal GrandTotal);

/// <summary>Bir ürünün aralıktaki toplamı (SQL'de gruplanmış).</summary>
public readonly record struct ProductSalesRow(int ProductId, int OrderCount, long Quantity, decimal TotalExVat);

/// <summary>Sıralama kuralları. Eşitlikte kimlik belirler; sıra her istekte aynı kalır.</summary>
public static class SalesRanking
{
    public const int DefaultLimit = 20;
    public const int MaxLimit = 100;

    public static List<CustomerSalesRow> Top(IEnumerable<CustomerSalesRow> rows, int limit) =>
        [.. rows.OrderByDescending(r => r.GrandTotal).ThenBy(r => r.CustomerId).Take(limit)];

    public static List<ProductSalesRow> Top(IEnumerable<ProductSalesRow> rows, TopProductSort sort, int limit)
    {
        var ordered = sort == TopProductSort.Quantity
            ? rows.OrderByDescending(r => r.Quantity).ThenByDescending(r => r.TotalExVat)
            : rows.OrderByDescending(r => r.TotalExVat).ThenByDescending(r => r.Quantity);
        return [.. ordered.ThenBy(r => r.ProductId).Take(limit)];
    }
}
