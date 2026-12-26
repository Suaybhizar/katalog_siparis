namespace KatalogSiparis.Application.Common.Exceptions;

/// <summary>
/// Kullanıcının onayladığı toplam artık geçerli değil (D-051). API bunu 409 ProblemDetails olarak döner;
/// <c>code</c> alanı "price-changed", <c>currentGrandTotal</c> alanı sunucunun toplamıdır.
/// </summary>
public sealed class PriceChangedException : Exception
{
    public const string Code = "price-changed";
    public const string DefaultMessage = "Fiyatlar değişti; sipariş onaylanmadan gönderilmedi.";

    public PriceChangedException(decimal currentGrandTotal) : base(DefaultMessage) => CurrentGrandTotal = currentGrandTotal;

    public PriceChangedException(string message) : base(message) { }

    public PriceChangedException(string message, Exception innerException) : base(message, innerException) { }

    public PriceChangedException() : base(DefaultMessage) { }

    public decimal CurrentGrandTotal { get; }
}
