namespace KatalogSiparis.Domain.Common;

/// <summary>EAN-13 barkod doğrulama ve kontrol hanesi hesabı.</summary>
public static class Ean13
{
    /// <summary>12 haneli gövdeye kontrol hanesini ekler.</summary>
    public static string WithCheckDigit(string first12)
    {
        if (first12.Length != 12 || !first12.All(char.IsAsciiDigit))
        {
            throw new ArgumentException("12 haneli sayı bekleniyor.", nameof(first12));
        }

        return first12 + CheckDigit(first12);
    }

    public static bool IsValid(string? barcode) =>
        barcode is { Length: 13 }
        && barcode.All(char.IsAsciiDigit)
        && barcode[12] - '0' == CheckDigit(barcode[..12]);

    private static int CheckDigit(string first12)
    {
        var sum = 0;
        for (var i = 0; i < 12; i++)
        {
            var digit = first12[i] - '0';
            sum += i % 2 == 0 ? digit : digit * 3;
        }

        return (10 - sum % 10) % 10;
    }
}
