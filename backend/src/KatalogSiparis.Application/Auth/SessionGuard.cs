using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Auth;

/// <summary>Access token'ın oturumu hâlâ açık mı? Her istekte tek sorgu (D-060).</summary>
public sealed class SessionGuard(IAppDbContext db, TimeProvider timeProvider)
{
    /// <summary>Oturum iptal edilmemiş, kullanıcı aktif, rolü ve müşterisi token'daki ile aynı olmalı.</summary>
    public Task<bool> IsOpenAsync(
        Guid sessionId, int userId, UserRole role, int? customerId, CancellationToken cancellationToken = default)
    {
        var now = timeProvider.GetUtcNow().UtcDateTime;
        return db.RefreshTokens.AnyAsync(t => t.SessionId == sessionId
            && t.UserId == userId
            && t.RevokedAt == null
            && t.ExpiresAt > now
            && t.User!.IsActive
            && t.User.Role == role
            && t.User.CustomerId == customerId, cancellationToken);
    }
}
