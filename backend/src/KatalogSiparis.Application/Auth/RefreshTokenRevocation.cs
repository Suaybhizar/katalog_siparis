using KatalogSiparis.Application.Common.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Auth;

internal static class RefreshTokenRevocation
{
    /// <summary>Kullanıcının bütün açık oturumlarını kapatır (şifre sıfırlama, pasifleştirme, rol değişikliği, token çalınması).</summary>
    public static Task<int> RevokeAllRefreshTokensAsync(this IAppDbContext db, int userId, DateTime now, CancellationToken cancellationToken) =>
        db.RefreshTokens
            .Where(t => t.UserId == userId && t.RevokedAt == null)
            .ExecuteUpdateAsync(s => s.SetProperty(t => t.RevokedAt, now), cancellationToken);
}
