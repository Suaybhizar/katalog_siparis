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

/// <summary>Bir durum geçişi. İlk kayıtta FromStatus boş. ChangedAt UTC.</summary>
public sealed record OrderStatusHistoryDto(
    OrderStatus? FromStatus,
    OrderStatus ToStatus,
    int ChangedByUserId,
    string ChangedByName,
    DateTime ChangedAt,
    string? Note);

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
