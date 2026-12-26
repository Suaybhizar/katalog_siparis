using System.Globalization;
using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Application.Customers;
using KatalogSiparis.Application.Pricing;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Domain.Pricing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace KatalogSiparis.Application.Orders;

/// <summary>
/// Sipariş oluşturma (D-040, D-044). Sıra: rolsüz veya başka müşteri adına isteyen bayi → 403; doğrulama → 400; aynı anahtarla sipariş varsa onu döner
/// (başkasınınsa 409); görünmeyen müşteri → 404; pasif müşteri, bulunamayan barkod, temsilcinin sınırı aşan
/// veya bayinin verdiği iskonto → 400; beklenen toplam tutmuyorsa → 409 (D-051). Fiyat sunucuda çözülür, satır tutarları <see cref="LineAmounts"/> ile hesaplanır.
/// </summary>
public sealed class OrderCreationService(
    IAppDbContext db,
    ICurrentUser currentUser,
    CustomerAccess customerAccess,
    PriceResolver priceResolver,
    OrderService orders,
    IValidator<CreateOrderInput> validator,
    IOptions<OrderOptions> options,
    TimeProvider timeProvider)
{
    public const string CustomerNotFoundMessage = "Müşteri bulunamadı.";
    public const string InactiveCustomerMessage = "Müşteri pasif; sipariş oluşturulamaz.";
    public const string KeyConflictMessage = "Bu istek anahtarı başka bir sipariş için kullanılmış.";

    public const string DealerDiscountMessage = "Bayi siparişinde iskonto girilemez.";
    public const string DealerCustomerMessage = "Yalnızca kendi firmanız adına sipariş verebilirsiniz.";

    public static string ProductNotFoundMessage(string barcode) => $"Barkod bulunamadı veya ürün satışta değil: {barcode}.";

    public static string MaxDiscountMessage(decimal max) =>
        $"İskonto oranı en fazla %{max.ToString("0.##", CultureInfo.GetCultureInfo("tr-TR"))} olabilir.";

    public async Task<OrderCreationResult> CreateAsync(CreateOrderInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        if (currentUser.Role is not (UserRole.Admin or UserRole.Staff or UserRole.SalesRep or UserRole.Dealer)
            || currentUser.UserId is not { } userId)
        {
            throw new ForbiddenException(OrderService.ForbiddenMessage);
        }

        input = ApplyDealerCustomer(Normalize(input));
        await RegistrationSupport.ValidateAsync(validator, input, cancellationToken);
        var key = input.IdempotencyKey!;

        if (await FindExistingAsync(key, userId, cancellationToken) is { } existing)
        {
            return existing;
        }

        var customerId = input.CustomerId!.Value;
        var customer = await customerAccess.Visible()
            .Where(c => c.Id == customerId)
            .Select(c => new { c.IsActive })
            .SingleOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(CustomerNotFoundMessage);
        if (!customer.IsActive)
        {
            throw RegistrationSupport.Invalid("customerId", InactiveCustomerMessage);
        }

        var items = input.Items!;
        var products = await LoadProductsAsync(customerId, items, cancellationToken);
        EnsureDiscountAllowed(items);

        var order = BuildDraft(input, key, customerId, userId, products);
        // Aynı anahtarlı sipariş yukarıda döndü: burada yalnızca henüz açılmamış sipariş reddedilir.
        if (input.ExpectedGrandTotal is { } expected && expected != order.GrandTotal)
        {
            throw new PriceChangedException(order.GrandTotal);
        }

        try
        {
            await db.ExecuteInTransactionAsync(async () =>
            {
                db.Orders.Add(order);
                await db.SaveChangesAsync(cancellationToken);

                // Numara Id'den üretilir; geçici numara aynı işlemde kalıcı olanla değişir.
                var now = timeProvider.GetUtcNow().UtcDateTime;
                order.OrderNumber = $"SP-{now.Year}-{order.Id:D6}";
                db.OrderStatusHistory.Add(order.ChangeStatus(OrderStatus.Submitted, userId, now, null));
                await db.SaveChangesAsync(cancellationToken);
            }, cancellationToken);
        }
        catch (UniqueConstraintException ex)
        {
            // Aynı anahtarla eşzamanlı ikinci istek: kaydı bırak, kazanan siparişi aynı kurala göre dön.
            Detach(order);
            return await FindExistingAsync(key, userId, cancellationToken)
                ?? throw new ConflictException(RegistrationSupport.ConcurrencyMessage, ex);
        }

        return new OrderCreationResult(await orders.GetAsync(order.Id, cancellationToken), Created: true);
    }

    private static CreateOrderInput Normalize(CreateOrderInput input) => input with
    {
        Note = string.IsNullOrWhiteSpace(input.Note) ? null : input.Note.Trim(),
        IdempotencyKey = input.IdempotencyKey?.Trim(),
        Items = input.Items?.Select(i => i is null ? i! : i with { Barcode = i.Barcode?.Trim() }).ToList(),
    };

    /// <summary>
    /// Bayinin müşterisi kullanıcısından alınır (D-044). Gövdede başka bir müşteri varsa, o müşteri var olsun
    /// olmasın aynı 403 döner (varlığı sızmaz).
    /// </summary>
    private CreateOrderInput ApplyDealerCustomer(CreateOrderInput input)
    {
        if (currentUser.Role != UserRole.Dealer)
        {
            return input;
        }
        if (currentUser.CustomerId is not { } own || (input.CustomerId is { } requested && requested != own))
        {
            throw new ForbiddenException(DealerCustomerMessage);
        }
        return input with { CustomerId = own };
    }

    private async Task<OrderCreationResult?> FindExistingAsync(string key, int userId, CancellationToken cancellationToken)
    {
        // Silinmiş sipariş de anahtarı tutar (benzersiz indeks); onu geri döndürmek yerine çakışma sayılır.
        var existing = await db.Orders.IgnoreQueryFilters().AsNoTracking()
            .Where(o => o.IdempotencyKey == key)
            .Select(o => new { o.Id, o.CreatedByUserId, o.IsDeleted })
            .SingleOrDefaultAsync(cancellationToken);
        if (existing is null)
        {
            return null;
        }
        if (existing.CreatedByUserId != userId || existing.IsDeleted)
        {
            throw new ConflictException(KeyConflictMessage);
        }
        return new OrderCreationResult(await orders.GetAsync(existing.Id, cancellationToken), Created: false);
    }

    private async Task<Dictionary<string, PricedProduct>> LoadProductsAsync(
        int customerId, IReadOnlyList<CreateOrderItemInput> items, CancellationToken cancellationToken)
    {
        var barcodes = items.Select(i => i.Barcode!).ToList();
        var scope = await priceResolver.GetScopeAsync(customerId, cancellationToken);
        var found = await priceResolver
            .Apply(db.Products.AsNoTracking().Where(p => p.IsActive && barcodes.Contains(p.Barcode)), scope)
            .ToListAsync(cancellationToken);
        var byBarcode = found.ToDictionary(p => p.Product.Barcode, StringComparer.OrdinalIgnoreCase);

        var failures = items
            .Select((item, index) => (item.Barcode!, index))
            .Where(x => !byBarcode.ContainsKey(x.Item1))
            .Select(x => new FluentValidation.Results.ValidationFailure($"items[{x.index}].barcode", ProductNotFoundMessage(x.Item1)))
            .ToList();
        if (failures.Count > 0)
        {
            throw new ValidationException(failures);
        }
        return byBarcode;
    }

    private void EnsureDiscountAllowed(IReadOnlyList<CreateOrderItemInput> items)
    {
        if (currentUser.Role is not (UserRole.SalesRep or UserRole.Dealer))
        {
            return;
        }
        var isDealer = currentUser.Role == UserRole.Dealer;
        var max = isDealer ? 0m : options.Value.SalesRepMaxDiscountRate;
        var message = isDealer ? DealerDiscountMessage : MaxDiscountMessage(max);
        var failures = items
            .Select((item, index) => (Rate: item.DiscountRate ?? 0m, index))
            .Where(x => x.Rate > max)
            .Select(x => new FluentValidation.Results.ValidationFailure($"items[{x.index}].discountRate", message))
            .ToList();
        if (failures.Count > 0)
        {
            throw new ValidationException(failures);
        }
    }

    private Order BuildDraft(
        CreateOrderInput input, string key, int customerId, int userId, Dictionary<string, PricedProduct> products)
    {
        var order = new Order
        {
            // Benzersiz indeks için geçici numara; Id alınınca SP-yyyy-nnnnnn olur.
            OrderNumber = "TMP-" + Guid.NewGuid().ToString("N")[..16],
            CustomerId = customerId,
            CreatedByUserId = userId,
            Status = OrderStatus.Draft,
            Note = input.Note,
            IdempotencyKey = key,
        };

        foreach (var item in input.Items!)
        {
            var priced = products[item.Barcode!];
            var product = priced.Product;
            var unitPrice = priced.Resolve().Price;
            var discountRate = item.DiscountRate ?? 0m;
            var amounts = LineAmounts.Calculate(unitPrice, item.Quantity, product.VatRate, discountRate);
            order.Items.Add(new OrderItem
            {
                ProductId = product.Id,
                Barcode = product.Barcode,
                ProductName = product.Name,
                Quantity = item.Quantity,
                UnitPriceExVat = unitPrice,
                VatRate = product.VatRate,
                DiscountRate = discountRate,
                LineDiscount = amounts.Discount,
                LineTotalExVat = amounts.NetExVat,
                LineVat = amounts.Vat,
            });
            order.SubtotalExVat += amounts.NetExVat;
            order.VatTotal += amounts.Vat;
        }
        order.GrandTotal = order.SubtotalExVat + order.VatTotal;

        order.StatusHistory.Add(new OrderStatusHistory
        {
            FromStatus = null,
            ToStatus = OrderStatus.Draft,
            ChangedByUserId = userId,
            ChangedAt = timeProvider.GetUtcNow().UtcDateTime,
        });
        return order;
    }

    private void Detach(Order order)
    {
        // Kopya üzerinde dön: bırakma işlemi gezinme koleksiyonlarını değiştirir.
        foreach (var entity in order.Items.Cast<object>().Concat(order.StatusHistory).Append(order).ToList())
        {
            db.Entry(entity).State = EntityState.Detached;
        }
    }
}
