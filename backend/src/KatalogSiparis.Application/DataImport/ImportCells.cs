using System.Globalization;
using System.Text.RegularExpressions;
using KatalogSiparis.Application.Common.Interfaces;

namespace KatalogSiparis.Application.DataImport;

/// <summary>Hücre çözümleme sonucu: ya değer ya hata mesajı.</summary>
internal readonly record struct Parsed<T>(T? Value, string? Error)
{
    public static implicit operator Parsed<T>(T value) => new(value, null);
    public static Parsed<T> Fail(string error) => new(default, error);
}

/// <summary>
/// Excel hücrelerini alan değerine çevirir. Belirsiz değer tahmin edilmez, hata olur: yanlış fiyat, eksik fiyattan kötüdür.
/// </summary>
internal static partial class ImportCells
{
    public const string RequiredMessage = "Bu alan zorunludur.";
    public const string LongBarcodeMessage =
        "Barkod sayı olarak yazılmış ve 15 haneden uzun; Excel son haneleri bozmuş olabilir. Sütunu metin biçimine çevirip yeniden yazın.";
    public const string BarcodeMessage = "Barkod yalnızca rakamlardan oluşmalıdır.";
    public const string IntegerMessage = "Tam sayı yazılmalıdır.";
    public const string VatMessage = "KDV oranı 0 ile 100 arasında tam sayı olmalıdır, ör. 20.";
    public const string PriceMessage = "Fiyat anlaşılamadı; 1.234,56 veya 89,90 biçiminde yazın.";
    public const string PriceScaleMessage = "Fiyat en fazla 2 ondalık hane içerebilir.";

    // Excel sayıları 15 anlamlı haneyle saklar.
    private const decimal MaxExactNumber = 999_999_999_999_999m;
    private const int MaxNumberLength = 24;

    public static string AmbiguousPriceMessage(string text) =>
        $"\"{text}\" belirsiz: binlik mi ondalık mı anlaşılmıyor. {text.Replace(".", "", StringComparison.Ordinal)} veya {text.Replace('.', ',')} biçiminde yazın.";

    public static Parsed<string> Text(ExcelCell cell) =>
        cell.Text.Length == 0 ? Parsed<string>.Fail(RequiredMessage) : cell.Text;

    public static Parsed<string> Barcode(ExcelCell cell)
    {
        if (cell.Text.Length == 0)
        {
            return Parsed<string>.Fail(RequiredMessage);
        }
        if (cell.Number is not { } number)
        {
            return cell.Text; // Rakam, uzunluk ve kontrol hanesi ürün doğrulayıcısında.
        }
        if (cell.IsPercent || number < 0 || number != decimal.Truncate(number))
        {
            return Parsed<string>.Fail(BarcodeMessage);
        }
        return number > MaxExactNumber
            ? Parsed<string>.Fail(LongBarcodeMessage)
            : number.ToString("0", CultureInfo.InvariantCulture);
    }

    public static Parsed<int> PackSize(ExcelCell cell) => Integer(cell, allowPercent: false, IntegerMessage);

    public static Parsed<decimal> VatRate(ExcelCell cell)
    {
        var parsed = Integer(cell, allowPercent: true, VatMessage);
        if (parsed.Error is not null)
        {
            return Parsed<decimal>.Fail(parsed.Error);
        }
        return parsed.Value is >= 0 and <= 100 ? (decimal)parsed.Value : Parsed<decimal>.Fail(VatMessage);
    }

    public static Parsed<decimal> Price(ExcelCell cell)
    {
        if (cell.Text.Length == 0)
        {
            return Parsed<decimal>.Fail(RequiredMessage);
        }
        if (cell.IsPercent)
        {
            return Parsed<decimal>.Fail(PriceMessage);
        }

        decimal price;
        if (cell.Number is { } number)
        {
            price = number;
        }
        else
        {
            var text = CurrencyAndSpaces().Replace(cell.Text, "");
            if (AmbiguousThousands().IsMatch(text))
            {
                return Parsed<decimal>.Fail(AmbiguousPriceMessage(text));
            }

            string invariant;
            if (TurkishNumber().IsMatch(text))
            {
                invariant = text.Replace(".", "", StringComparison.Ordinal).Replace(',', '.');
            }
            else if (DotDecimal().IsMatch(text))
            {
                invariant = text;
            }
            else
            {
                return Parsed<decimal>.Fail(PriceMessage);
            }
            if (text.Length > MaxNumberLength)
            {
                return Parsed<decimal>.Fail(PriceMessage);
            }
            price = decimal.Parse(invariant, NumberStyles.AllowDecimalPoint, CultureInfo.InvariantCulture);
        }

        return decimal.Round(price, 2) == price ? price : Parsed<decimal>.Fail(PriceScaleMessage);
    }

    private static Parsed<int> Integer(ExcelCell cell, bool allowPercent, string message)
    {
        if (cell.Text.Length == 0)
        {
            return Parsed<int>.Fail(RequiredMessage);
        }
        if (cell.IsPercent && !allowPercent)
        {
            return Parsed<int>.Fail(message);
        }
        if (cell.Number is { } number)
        {
            return number == decimal.Truncate(number) && Math.Abs(number) <= int.MaxValue
                ? (int)number
                : Parsed<int>.Fail(message);
        }

        var text = cell.Text;
        if (allowPercent)
        {
            text = text.Trim('%', ' ');
        }
        return int.TryParse(text, NumberStyles.None, CultureInfo.InvariantCulture, out var value)
            ? value
            : Parsed<int>.Fail(message);
    }

    [GeneratedRegex(@"\s|₺|TL", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex CurrencyAndSpaces();

    /// <summary>"1.234": Türkçede 1234, İngilizcede 1,234.</summary>
    [GeneratedRegex(@"^[0-9]{1,3}\.[0-9]{3}$")]
    private static partial Regex AmbiguousThousands();

    /// <summary>"1234", "1234,5", "1.234,56", "1.234.567".</summary>
    [GeneratedRegex(@"^([0-9]+|[0-9]{1,3}(\.[0-9]{3})+)(,[0-9]+)?$")]
    private static partial Regex TurkishNumber();

    /// <summary>"89.9", "89.90": bir veya iki hane binlik ayracı olamaz.</summary>
    [GeneratedRegex(@"^[0-9]+\.[0-9]{1,2}$")]
    private static partial Regex DotDecimal();
}
