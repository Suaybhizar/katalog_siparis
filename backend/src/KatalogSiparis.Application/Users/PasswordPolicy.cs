using System.Collections.Frozen;

namespace KatalogSiparis.Application.Users;

/// <summary>
/// Tahmin edilebilir şifreleri reddeder (ASVS 6.2.4, 6.2.5, 6.2.11; D-061). Harf/rakam/simge zorunluluğu bilerek yoktur:
/// kullanıcıyı "Password123" gibi kalıplara iter. Ayrı bir pakete veya internet hizmetine şifre gönderilmez.
/// </summary>
public static class PasswordPolicy
{
    public const string TooCommonMessage = "Bu şifre çok yaygın veya kolay tahmin edilir; başka bir şifre seçin.";
    public const string ContainsEmailMessage = "Şifre e-posta adresinizi içeremez.";

    // Yaygın şifreler (SecLists, MIT): en sık 10.000 tanesi, hepsi en az 10 karakter ve küçük harf.
    private static readonly Lazy<FrozenSet<string>> Common = new(Load);

    /// <summary>Firmayı, uygulamayı ve rolleri anlatan kelimeler; uzun olan önce çıkarılır.</summary>
    private static readonly string[] ContextWords =
        ["kozmetik", "personel", "temsilci", "yonetici", "katalog", "siparis", "toptan", "admin", "sifre", "parola", "bayi"];

    private const int MinEmailNameLength = 4;
    private const int MinOwnLetters = 4;

    /// <summary>Sorun yoksa null. Uzunluk kuralı doğrulayıcıdadır.</summary>
    public static string? Problem(string password, string? email = null)
    {
        ArgumentNullException.ThrowIfNull(password);
        var folded = Fold(password);
        if (Common.Value.Contains(folded) || IsSequence(folded) || folded.Distinct().Count() < MinOwnLetters || IsOnlyContext(folded))
        {
            return TooCommonMessage;
        }

        var name = email is null ? "" : Fold(email.Split('@')[0]);
        return name.Length >= MinEmailNameLength && folded.Contains(name, StringComparison.Ordinal) ? ContainsEmailMessage : null;
    }

    /// <summary>"Katalog2026!!": bilinen kelimeler çıkınca kullanıcıya ait harf kalmıyor.</summary>
    private static bool IsOnlyContext(string folded)
    {
        var rest = folded;
        foreach (var word in ContextWords)
        {
            rest = rest.Replace(word, "", StringComparison.Ordinal);
        }
        return rest.Length != folded.Length && rest.Count(char.IsLetter) < MinOwnLetters && rest.Length < 10;
    }

    /// <summary>"1234567890123", "abcdefghijkl" ve tersleri.</summary>
    private static bool IsSequence(string value)
    {
        static bool Steps(string text, int step)
        {
            for (var i = 1; i < text.Length; i++)
            {
                var (previous, current) = (text[i - 1], text[i]);
                var wraps = char.IsAsciiDigit(previous) && char.IsAsciiDigit(current) && (previous - '0' + step + 10) % 10 == current - '0';
                if (current - previous != step && !wraps)
                {
                    return false;
                }
            }
            return true;
        }

        return Steps(value, 1) || Steps(value, -1);
    }

    private static string Fold(string value) => string.Create(value.Length, value, static (buffer, source) =>
    {
        for (var i = 0; i < source.Length; i++)
        {
            buffer[i] = source[i] switch
            {
                'İ' or 'I' or 'ı' => 'i',
                'Ş' or 'ş' => 's',
                'Ğ' or 'ğ' => 'g',
                'Ü' or 'ü' => 'u',
                'Ö' or 'ö' => 'o',
                'Ç' or 'ç' => 'c',
                var c => char.ToLowerInvariant(c),
            };
        }
    });

    private static FrozenSet<string> Load()
    {
        using var stream = typeof(PasswordPolicy).Assembly.GetManifestResourceStream("common-passwords.txt")
            ?? throw new InvalidOperationException("Yaygın şifre listesi derlemede yok.");
        using var reader = new StreamReader(stream);
        var words = new HashSet<string>(StringComparer.Ordinal);
        while (reader.ReadLine() is { } line)
        {
            words.Add(line.Trim());
        }
        return words.ToFrozenSet(StringComparer.Ordinal);
    }
}
