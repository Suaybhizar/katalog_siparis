using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Infrastructure.Identity;
using Microsoft.AspNetCore.Identity;

namespace KatalogSiparis.UnitTests.Identity;

public sealed class PasswordHasherAdapterTests
{
    private const string Password = "mavi deniz kopru";
    private readonly PasswordHasherAdapter _hasher = new();

    [Fact]
    public void Own_hash_is_accepted_and_wrong_password_is_rejected()
    {
        var hash = _hasher.Hash(Password);

        _hasher.Verify(hash, Password).Should().Be(PasswordVerification.Success);
        _hasher.Verify(hash, Password + "x").Should().Be(PasswordVerification.Failed);
    }

    [Fact]
    public void Hash_with_the_old_iteration_count_is_accepted_but_must_be_renewed()
    {
        var user = new User { Email = "", PasswordHash = "", FullName = "" };
        var old = new PasswordHasher<User>().HashPassword(user, Password);

        _hasher.Verify(old, Password).Should().Be(PasswordVerification.SuccessRehashNeeded);
    }
}
