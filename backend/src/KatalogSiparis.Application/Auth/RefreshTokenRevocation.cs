using KatalogSiparis.Application.Common.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Auth;

internal static class RefreshTokenRevocation
{
    /// <summary>Kullanıcının bütün açık oturumlarını kapatır (şifre sıfırlama, pasifleştirme, rol değişikliği, token çalınması).</summary>
    /// <param name="exceptSessionId">Verilirse bu oturum açık kalır (kullanıcı kendi şifresini değiştirdi).</param>
    public static Task<int> RevokeAllRefreshTokensAsync(
        this IAppDbContext db, int userId, DateTime now, CancellationToken cancellationToken, Guid? exceptSessionId = null) =>
        db.RefreshTokens
            .Where(t => t.UserId == userId && t.RevokedAt == null && (exceptSessionId == null || t.SessionId != exceptSessionId))
            .ExecuteUpdateAsync(s => s.SetProperty(t => t.RevokedAt, now), cancellationToken);
}
