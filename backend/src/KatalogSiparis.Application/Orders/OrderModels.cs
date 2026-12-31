using System.Text.Json.Serialization;
using FluentValidation;
using KatalogSiparis.Application.Common.Json;
using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.Application.Orders;

/// <summary>
/// Sipariş detayı. Tutarlar metin (D-030) ve sunucuda hesaplanmış.
/// <see cref="AllowedTransitions"/>: isteği yapan kullanıcının şu an yapabileceği geçişler (arayüz düğmeleri için;
/// asıl kontrol yine sunucuda).
/// </summary>
public sealed record OrderDto(
    int Id,
    string OrderNumber,
    int CustomerId,
    string CustomerTitle,
    OrderStatus Status,
    string? Note,
    DateTime CreatedAt,
    DateTime? SubmittedAt,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal SubtotalExVat,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal VatTotal,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal GrandTotal,
    IReadOnlyList<OrderItemDto> Items,
    IReadOnlyList<OrderStatusHistoryDto> History,
    IReadOnlyList<OrderStatus> AllowedTransitions);

/// <summary>Sipariş listesi satırı; tutarlar metin (D-030), tarihler UTC.</summary>
public sealed record OrderSummaryDto(
    int Id,
    string OrderNumber,
    int CustomerId,
    string CustomerTitle,
    OrderStatus Status,
    DateTime CreatedAt,
    DateTime? SubmittedAt,
    int LineCount,
    int TotalQuantity,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal SubtotalExVat,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal VatTotal,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal GrandTotal);

/// <summary><paramref name="Status"/> metin enum adıdır (ör. Submitted); geçersizse 400.</summary>
public sealed record OrderListQuery(int Page = 1, int PageSize = 20, string? Status = null, int? CustomerId = null);

public sealed record OrderItemDto(
    int Id,
    string Barcode,
    string ProductName,
    int Quantity,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal UnitPriceExVat,
    decimal VatRate,
    decimal DiscountRate,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal LineDiscount,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal LineTotalExVat,
    [property: JsonConverter(typeof(MoneyJsonConverter))] decimal LineVat);

/// <summary>
/// Bir durum geçişi. İlk kayıtta FromStatus boş. ChangedAt UTC. <paramref name="AuthorizedByName"/>: geçiş yönetici
/// izniyle yapıldıysa izni veren Admin; bayiye her zaman boş döner (D-057).
/// </summary>
public sealed record OrderStatusHistoryDto(
    OrderStatus? FromStatus,
    OrderStatus ToStatus,
    int ChangedByUserId,
    string ChangedByName,
    DateTime ChangedAt,
    string? Note,
    string? AuthorizedByName = null);

/// <summary>Durum değiştirme isteği. Not isteğe bağlı (ör. iptal nedeni).</summary>
public sealed record ChangeOrderStatusInput(OrderStatus? ToStatus, string? Note = null);

internal sealed class ChangeOrderStatusInputValidator : AbstractValidator<ChangeOrderStatusInput>
{
    public const int MaxNoteLength = 500;

    public ChangeOrderStatusInputValidator()
    {
        RuleFor(i => i.ToStatus)
            .NotNull().WithMessage("Yeni durum (toStatus) zorunludur.")
            .IsInEnum().WithMessage("Yeni durum geçersiz.");
        RuleFor(i => i.Note)
            .MaximumLength(MaxNoteLength).WithMessage($"Not en fazla {MaxNoteLength} karakter olabilir.");
    }
}

/// <summary>
/// Sipariş oluşturma isteği. Yalnızca bu alanlar okunur; fiyat ve toplam istemciden alınmaz (sunucu hesaplar).
/// <see cref="IdempotencyKey"/>: istemcinin ürettiği, aynı gönderimin tekrarında aynı kalan anahtar (D-040).
/// <see cref="ExpectedGrandTotal"/>: kullanıcının onayladığı toplam. Yalnızca karşılaştırılır, siparişe yazılmaz;
/// sunucunun toplamı farklıysa sipariş açılmaz (D-051).
/// </summary>
public sealed record CreateOrderInput(
    int? CustomerId,
    string? IdempotencyKey,
    IReadOnlyList<CreateOrderItemInput>? Items,
    string? Note = null,
    [property: JsonConverter(typeof(NullableMoneyJsonConverter))] decimal? ExpectedGrandTotal = null);

/// <summary>Sipariş satırı: barkod, adet ve isteğe bağlı satır iskontosu (yüzde, D-035).</summary>
public sealed record CreateOrderItemInput(string? Barcode, int Quantity, decimal? DiscountRate = null);

/// <summary>Oluşturma sonucu: yeni sipariş mi açıldı, yoksa aynı anahtarla açılmış sipariş mi döndü.</summary>
public sealed record OrderCreationResult(OrderDto Order, bool Created);

internal sealed class CreateOrderInputValidator : AbstractValidator<CreateOrderInput>
{
    public const int MaxNoteLength = 1000;
    public const int MaxItems = 200;
    public const int MaxQuantity = 100_000;
    public const int MaxBarcodeLength = 32;

    public CreateOrderInputValidator()
    {
        RuleFor(i => i.CustomerId)
            .NotNull().WithMessage("Müşteri (customerId) zorunludur.")
            .GreaterThan(0).WithMessage("Müşteri geçersiz.");
        RuleFor(i => i.Note)
            .MaximumLength(MaxNoteLength).WithMessage($"Not en fazla {MaxNoteLength} karakter olabilir.");
        RuleFor(i => i.IdempotencyKey)
            .Cascade(CascadeMode.Stop)
            .NotEmpty().WithMessage("İstek anahtarı (idempotencyKey) zorunludur.")
            .Length(8, 64).WithMessage("İstek anahtarı 8-64 karakter olmalıdır.")
            .Matches("^[A-Za-z0-9-]+$").WithMessage("İstek anahtarı yalnızca harf, rakam ve tire içerebilir.");
        RuleFor(i => i.Items)
            .Cascade(CascadeMode.Stop)
            .NotEmpty().WithMessage("Sipariş en az bir satır içermelidir.")
            .Must(items => items!.Count <= MaxItems).WithMessage($"Sipariş en fazla {MaxItems} satır içerebilir.")
            .Must(items => DuplicateBarcode(items!) is null)
            .WithMessage(i => $"Aynı barkod birden fazla satırda olamaz: {DuplicateBarcode(i.Items!)}.");
        RuleForEach(i => i.Items)
            .NotNull().WithMessage("Satır boş olamaz.")
            .SetValidator(new CreateOrderItemInputValidator());
    }

    private static string? DuplicateBarcode(IReadOnlyList<CreateOrderItemInput> items) =>
        items.Where(i => !string.IsNullOrEmpty(i?.Barcode))
            .GroupBy(i => i.Barcode!, StringComparer.OrdinalIgnoreCase)
            .FirstOrDefault(g => g.Count() > 1)?.Key;
}

internal sealed class CreateOrderItemInputValidator : AbstractValidator<CreateOrderItemInput>
{
    public CreateOrderItemInputValidator()
    {
        RuleFor(i => i.Barcode)
            .NotEmpty().WithMessage("Barkod zorunludur.")
            .MaximumLength(CreateOrderInputValidator.MaxBarcodeLength)
            .WithMessage($"Barkod en fazla {CreateOrderInputValidator.MaxBarcodeLength} karakter olabilir.");
        RuleFor(i => i.Quantity)
            .InclusiveBetween(1, CreateOrderInputValidator.MaxQuantity)
            .WithMessage($"Adet 1 ile {CreateOrderInputValidator.MaxQuantity} arasında olmalıdır.");
        RuleFor(i => i.DiscountRate)
            .Cascade(CascadeMode.Stop)
            .InclusiveBetween(0m, 100m).WithMessage("İskonto oranı 0 ile 100 arasında olmalıdır.")
            .PrecisionScale(5, 2, ignoreTrailingZeros: true).WithMessage("İskonto oranı en fazla 2 ondalık hane içerebilir.");
    }
}
