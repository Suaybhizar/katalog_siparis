using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using Microsoft.AspNetCore.Identity;
using Microsoft.Extensions.Options;

namespace KatalogSiparis.Infrastructure.Identity;

/// <summary>ASP.NET Core <see cref="PasswordHasher{TUser}"/> (PBKDF2) sarmalayıcısı.</summary>
public sealed class PasswordHasherAdapter : IPasswordHasher
{
    /// <summary>
    /// PBKDF2-HMAC-SHA512 için OWASP Password Storage Cheat Sheet değeri (2027-01-02'de bakıldı; .NET varsayılanı 100.000).
    /// Daha az turla üretilmiş hash'ler ilk başarılı girişte yenilenir.
    /// </summary>
    public const int Iterations = 220_000;

    private readonly PasswordHasher<User> _inner = new(Options.Create(new PasswordHasherOptions { IterationCount = Iterations }));

    // PasswordHasher kullanıcı nesnesini kullanmaz; boş örnek yeterli.
    private static readonly User Placeholder = new() { Email = "", PasswordHash = "", FullName = "" };

    public string Hash(string password) => _inner.HashPassword(Placeholder, password);

    public PasswordVerification Verify(string hash, string password) =>
        _inner.VerifyHashedPassword(Placeholder, hash, password) switch
        {
            PasswordVerificationResult.Success => PasswordVerification.Success,
            PasswordVerificationResult.SuccessRehashNeeded => PasswordVerification.SuccessRehashNeeded,
            _ => PasswordVerification.Failed,
        };
}
