using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using Microsoft.AspNetCore.Identity;

namespace KatalogSiparis.Infrastructure.Identity;

/// <summary>ASP.NET Core <see cref="PasswordHasher{TUser}"/> (PBKDF2) sarmalayıcısı.</summary>
public sealed class PasswordHasherAdapter : IPasswordHasher
{
    private readonly PasswordHasher<User> _inner = new();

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
