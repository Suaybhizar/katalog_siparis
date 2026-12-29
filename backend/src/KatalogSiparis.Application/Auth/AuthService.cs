using System.Globalization;
using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Auth;

/// <summary>
/// Giriş, token yenileme ve çıkış (D-025).
/// <list type="bullet">
/// <item>Giriş başarısızsa sebep söylenmez: yanlış e-posta, yanlış şifre, pasif veya kilitli hesap aynı 401'i alır.</item>
/// <item>Art arda başarısız denemeden sonra hesap geçici kilitlenir. Sayaç tek SQL güncellemesiyle artar (eşzamanlı denemeler sayılır).</item>
/// <item>Refresh token her kullanımda yenisiyle değişir (rotasyon). İptal edilmiş, yerine yenisi verilmiş bir token
/// tekrar gelirse çalınmış sayılır: kullanıcının tüm oturumları kapatılır.</item>
/// </list>
/// </summary>
public sealed class AuthService(
    IAppDbContext db,
    IPasswordHasher passwordHasher,
    ITokenService tokenService,
    IValidator<LoginInput> loginValidator,
    IValidator<RefreshInput> refreshValidator,
    LockoutPolicy lockout,
    ICurrentUser currentUser,
    TimeProvider timeProvider)
{
    public const string InvalidCredentialsMessage = "E-posta veya şifre hatalı.";
    public const string SessionExpiredMessage = "Oturumunuzun süresi doldu, lütfen tekrar giriş yapın.";

    public const string LoginAction = "Giriş";
    public const string FailedLoginAction = "Başarısız giriş";
    public const string LockedOutAction = "Hesap kilitlendi";
    public const string TokenReuseAction = "Yenileme anahtarı tekrar kullanıldı";

    /// <summary>
    /// Rotasyonla az önce değiştirilmiş bir token bu süre içinde tekrar gelirse çalınma sayılmaz, yalnızca 401 döner.
    /// Aynı tarayıcının iki sekmesi aynı anda yenileyebilir (D-029).
    /// </summary>
    public static readonly TimeSpan RefreshReuseGracePeriod = TimeSpan.FromSeconds(30);

    /// <summary>Süresi bu kadar önce dolmuş yenileme kayıtları girişte silinir; tablo sınırsız büyümesin.</summary>
    public static readonly TimeSpan ExpiredTokenRetention = TimeSpan.FromDays(30);

    // Kullanıcı yokken de bir hash doğrulanır: yanıt süresinden e-postanın kayıtlı olup olmadığı anlaşılmasın.
    private static string? _dummyHash;

    public async Task<AuthResult> LoginAsync(LoginInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        await RegistrationSupport.ValidateAsync(loginValidator, input, cancellationToken);
        var email = NormalizeEmail(input.Email);
        var now = Now;

        var user = await db.Users.SingleOrDefaultAsync(u => u.Email == email, cancellationToken);
        if (user is null)
        {
            passwordHasher.Verify(_dummyHash ??= passwordHasher.Hash(Guid.NewGuid().ToString()), input.Password);
            throw new AuthenticationFailedException(InvalidCredentialsMessage);
        }

        var verification = passwordHasher.Verify(user.PasswordHash, input.Password);

        if (user.LockoutEnd > now)
        {
            // Kilitliyken doğru şifre de reddedilir, sayaç artmaz (kilit süresi uzamaz).
            throw new AuthenticationFailedException(InvalidCredentialsMessage);
        }

        if (verification == PasswordVerification.Failed)
        {
            await RegisterFailureAsync(user.Id, now, cancellationToken);
            throw new AuthenticationFailedException(InvalidCredentialsMessage);
        }

        if (!user.IsActive)
        {
            throw new AuthenticationFailedException(InvalidCredentialsMessage);
        }

        if (user.FailedLoginCount > 0 || user.LockoutEnd is not null)
        {
            await db.Users.Where(u => u.Id == user.Id).ExecuteUpdateAsync(s => s
                .SetProperty(u => u.FailedLoginCount, 0)
                .SetProperty(u => u.LockoutEnd, (DateTime?)null), cancellationToken);
        }

        if (verification == PasswordVerification.SuccessRehashNeeded)
        {
            var newHash = passwordHasher.Hash(input.Password);
            await db.Users.Where(u => u.Id == user.Id)
                .ExecuteUpdateAsync(s => s.SetProperty(u => u.PasswordHash, newHash), cancellationToken);
        }

        var cutoff = now - ExpiredTokenRetention;
        await db.RefreshTokens.Where(t => t.UserId == user.Id && t.ExpiresAt < cutoff).ExecuteDeleteAsync(cancellationToken);

        db.AuditLogs.Add(Audit(LoginAction, user.Id));
        return await IssueAsync(user, cancellationToken);
    }

    public async Task<AuthResult> RefreshAsync(RefreshInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        await RegistrationSupport.ValidateAsync(refreshValidator, input, cancellationToken);
        var hash = tokenService.HashRefreshToken(input.RefreshToken);
        var now = Now;

        var stored = await db.RefreshTokens
            .Include(t => t.User)
            .SingleOrDefaultAsync(t => t.TokenHash == hash, cancellationToken);
        if (stored?.User is null)
        {
            throw new AuthenticationFailedException(SessionExpiredMessage);
        }

        if (stored.RevokedAt is not null)
        {
            // Tolerans içindeki tekrar (çoklu sekme, eşzamanlı yenileme) oturumları kapatmaz.
            if (stored.ReplacedByTokenHash is not null && now - stored.RevokedAt.Value > RefreshReuseGracePeriod)
            {
                // Rotasyonla değiştirilmiş token tolerans süresinden sonra geldi: çalınmış olabilir. Tüm oturumlar kapanır.
                await db.RevokeAllRefreshTokensAsync(stored.UserId, now, cancellationToken);
                db.AuditLogs.Add(Audit(TokenReuseAction, stored.UserId));
                await db.SaveChangesAsync(cancellationToken);
            }
            throw new AuthenticationFailedException(SessionExpiredMessage);
        }

        if (stored.ExpiresAt <= now || !stored.User.IsActive || stored.User.LockoutEnd > now)
        {
            throw new AuthenticationFailedException(SessionExpiredMessage);
        }

        var next = tokenService.CreateRefreshToken();

        // Koşullu güncelleme: aynı token'la eşzamanlı iki yenilemeden yalnızca biri kazanır.
        var rotated = await db.RefreshTokens
            .Where(t => t.Id == stored.Id && t.RevokedAt == null)
            .ExecuteUpdateAsync(s => s
                .SetProperty(t => t.RevokedAt, now)
                .SetProperty(t => t.ReplacedByTokenHash, next.Hash), cancellationToken);
        if (rotated == 0)
        {
            throw new AuthenticationFailedException(SessionExpiredMessage);
        }

        return await IssueAsync(stored.User, cancellationToken, next);
    }

    /// <summary>Refresh token'ı iptal eder. Token geçersizse de sessizce biter (bilgi sızdırmaz).</summary>
    public async Task LogoutAsync(RefreshInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        if (string.IsNullOrWhiteSpace(input.RefreshToken) || input.RefreshToken.Length > 200)
        {
            return;
        }

        var hash = tokenService.HashRefreshToken(input.RefreshToken);
        var now = Now;
        await db.RefreshTokens
            .Where(t => t.TokenHash == hash && t.RevokedAt == null)
            .ExecuteUpdateAsync(s => s.SetProperty(t => t.RevokedAt, now), cancellationToken);
    }

    /// <summary>Token'daki kullanıcının güncel bilgisi. Kullanıcı pasifleştirildiyse 401.</summary>
    public async Task<UserSummary> GetCurrentAsync(CancellationToken cancellationToken = default)
    {
        var id = currentUser.UserId ?? throw new AuthenticationFailedException(SessionExpiredMessage);
        var user = await db.Users.AsNoTracking().SingleOrDefaultAsync(u => u.Id == id, cancellationToken);
        if (user is not { IsActive: true })
        {
            throw new AuthenticationFailedException(SessionExpiredMessage);
        }
        return ToSummary(user);
    }

    public static string NormalizeEmail(string email) => email.Trim().ToLowerInvariant();

    public static UserSummary ToSummary(User user) =>
        new(user.Id, user.Email, user.FullName, user.Role.ToString(), user.CustomerId);

    private async Task RegisterFailureAsync(int userId, DateTime now, CancellationToken cancellationToken)
    {
        await db.Users.Where(u => u.Id == userId)
            .ExecuteUpdateAsync(s => s.SetProperty(u => u.FailedLoginCount, u => u.FailedLoginCount + 1), cancellationToken);

        var lockoutEnd = now.Add(lockout.Duration);
        var locked = await db.Users
            .Where(u => u.Id == userId && u.FailedLoginCount >= lockout.MaxFailedAttempts)
            .ExecuteUpdateAsync(s => s
                .SetProperty(u => u.FailedLoginCount, 0)
                .SetProperty(u => u.LockoutEnd, lockoutEnd), cancellationToken);

        db.AuditLogs.Add(Audit(locked > 0 ? LockedOutAction : FailedLoginAction, userId));
        await db.SaveChangesAsync(cancellationToken);
    }

    private async Task<AuthResult> IssueAsync(User user, CancellationToken cancellationToken, NewRefreshToken? refresh = null)
    {
        refresh ??= tokenService.CreateRefreshToken();
        var access = tokenService.CreateAccessToken(user);
        db.RefreshTokens.Add(new RefreshToken { UserId = user.Id, TokenHash = refresh.Hash, ExpiresAt = refresh.ExpiresAt });
        await db.SaveChangesAsync(cancellationToken);
        return new AuthResult(access.Token, access.ExpiresAt, refresh.Token, refresh.ExpiresAt, ToSummary(user));
    }

    // Şifre, token ve e-posta denetim kaydına yazılmaz; yalnızca kullanıcı kimliği ve IP.
    private AuditLog Audit(string action, int userId) => new()
    {
        UserId = userId,
        Action = action,
        Entity = nameof(User),
        EntityId = userId.ToString(CultureInfo.InvariantCulture),
        Ip = currentUser.IpAddress,
    };

    private DateTime Now => timeProvider.GetUtcNow().UtcDateTime;
}
