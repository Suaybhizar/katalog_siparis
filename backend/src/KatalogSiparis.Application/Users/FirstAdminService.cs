using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Users;

/// <summary>
/// İlk yönetici. Kullanıcıyı yalnızca Admin ekleyebildiği için boş veritabanında tek giriş yolu budur.
/// Yalnızca sunucudaki komuttan çağrılır, API ucu yoktur; aktif yönetici varsa reddeder.
/// </summary>
public sealed class FirstAdminService(IAppDbContext db, UserService users)
{
    public const string AdminExistsMessage = "Aktif bir yönetici zaten var; yeni kullanıcıyı uygulamadan ekleyin.";

    public async Task<UserDto> CreateAsync(string email, string fullName, string password, CancellationToken cancellationToken = default)
    {
        if (await db.Users.AnyAsync(u => u.Role == UserRole.Admin && u.IsActive, cancellationToken))
        {
            throw new ConflictException(AdminExistsMessage);
        }
        return await users.CreateAsync(new CreateUserInput(email, password, fullName, UserRole.Admin), cancellationToken);
    }
}
