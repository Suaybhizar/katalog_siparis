using System.Globalization;
using System.Text.Json;
using FluentValidation;
using KatalogSiparis.Application.Auth;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Users;

/// <summary>
/// Kullanıcı yönetimi (yalnızca admin; yetki API'de). Kendi kendine kayıt yok (D-027).
/// Pasifleştirme, rol değişikliği ve şifre sıfırlamada kullanıcının açık oturumları kapatılır.
/// Denetim kaydına şifre, e-posta ve ad yazılmaz; yalnızca rol, aktiflik, müşteri ve sipariş durumu izni.
/// </summary>
public sealed class UserService(
    IAppDbContext db,
    IPasswordHasher passwordHasher,
    IValidator<CreateUserInput> createValidator,
    IValidator<UpdateUserInput> updateValidator,
    IValidator<ResetPasswordInput> passwordValidator,
    ICurrentUser currentUser,
    TimeProvider timeProvider)
{
    public const string DuplicateEmailMessage = "Bu e-postayla kayıtlı bir kullanıcı zaten var.";
    public const string NotFoundMessage = "Kullanıcı bulunamadı.";
    public const string SelfChangeMessage = "Kendi hesabınızı pasif yapamaz veya rolünüzü değiştiremezsiniz.";

    public const string CreatedAction = "Kullanıcı eklendi";
    public const string UpdatedAction = "Kullanıcı güncellendi";
    public const string PasswordResetAction = "Şifre sıfırlandı";

    public async Task<PagedResult<UserDto>> ListAsync(
        int page, int pageSize, string? role = null, bool? isActive = null, CancellationToken cancellationToken = default)
    {
        Paging.Validate(page, pageSize);
        var now = Now;
        var query = db.Users.AsNoTracking();
        if (!string.IsNullOrWhiteSpace(role))
        {
            // Sayısal değer kabul edilmez; yalnızca rol adı.
            if (int.TryParse(role, out _) || !Enum.TryParse<UserRole>(role.Trim(), ignoreCase: true, out var parsed) || !Enum.IsDefined(parsed))
            {
                throw RegistrationSupport.Invalid("role", "Rol geçersiz.");
            }
            query = query.Where(u => u.Role == parsed);
        }
        if (isActive is { } active)
        {
            query = query.Where(u => u.IsActive == active);
        }
        var total = await query.CountAsync(cancellationToken);
        var users = await query
            .Include(u => u.Customer).Include(u => u.OrderStatusGrantedByUser)
            .OrderBy(u => u.Id)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .ToListAsync(cancellationToken);
        return new PagedResult<UserDto>([.. users.Select(u => ToDto(u, now))], page, pageSize, total);
    }

    public async Task<UserDto> GetAsync(int id, CancellationToken cancellationToken = default)
    {
        var user = await db.Users.AsNoTracking().Include(u => u.Customer).Include(u => u.OrderStatusGrantedByUser).SingleOrDefaultAsync(u => u.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);
        return ToDto(user, Now);
    }

    public async Task<UserDto> CreateAsync(CreateUserInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        input = input with { Email = input.Email is null ? "" : AuthService.NormalizeEmail(input.Email), FullName = input.FullName?.Trim() ?? "" };
        await RegistrationSupport.ValidateAsync(createValidator, input, cancellationToken);
        await EnsureCustomerExistsAsync(input.CustomerId, cancellationToken);

        if (await db.Users.AnyAsync(u => u.Email == input.Email, cancellationToken))
        {
            throw new ConflictException(DuplicateEmailMessage);
        }

        var user = new User
        {
            Email = input.Email,
            FullName = input.FullName,
            Role = input.Role,
            CustomerId = input.CustomerId,
            PasswordHash = passwordHasher.Hash(input.Password),
        };
        if (input.CanChangeOrderStatus == true)
        {
            user.GrantOrderStatus(CurrentAdminId, Now);
        }
        // Tek işlem: denetim kaydı yazılamazsa kullanıcı da eklenmez.
        await db.ExecuteInTransactionAsync(async () =>
        {
            db.ClearTracking();
            user.Id = 0;
            db.Users.Add(user);
            await RegistrationSupport.SaveAsync(db, DuplicateEmailMessage, cancellationToken, user);

            db.AuditLogs.Add(Audit(CreatedAction, user.Id, null, Snapshot(user)));
            await db.SaveChangesAsync(cancellationToken);
        }, cancellationToken);
        await LoadNamesAsync(user, cancellationToken);
        return ToDto(user, Now);
    }

    public async Task<UserDto> UpdateAsync(int id, UpdateUserInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        input = input with { FullName = input.FullName?.Trim() ?? "" };
        await RegistrationSupport.ValidateAsync(updateValidator, input, cancellationToken);

        var user = await db.Users.SingleOrDefaultAsync(u => u.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);

        // Yöneticinin kendini kilitleyip sistemi yöneticisiz bırakmasını önler.
        if (id == currentUser.UserId && (!input.IsActive || input.Role != user.Role))
        {
            throw RegistrationSupport.Invalid(nameof(input.IsActive), SelfChangeMessage);
        }
        await EnsureCustomerExistsAsync(input.CustomerId, cancellationToken);

        var oldValues = Snapshot(user);
        var roleChanged = user.Role != input.Role;
        var endSessions = (user.IsActive && !input.IsActive) || roleChanged || user.CustomerId != input.CustomerId;

        // İstemcinin okuduğu sürüm: arada başka biri değiştirdiyse kaydetme 409 verir.
        db.Entry(user).Property(u => u.RowVersion).OriginalValue = input.RowVersion;
        user.FullName = input.FullName;
        user.Role = input.Role;
        user.CustomerId = input.CustomerId;
        user.IsActive = input.IsActive;
        // Rol değişince eski izin düşer: başka bir rolde kapsamı farklıdır, yeniden verilmesi gerekir.
        if (roleChanged || input.CanChangeOrderStatus == false)
        {
            user.RevokeOrderStatus();
        }
        if (input.CanChangeOrderStatus == true)
        {
            user.GrantOrderStatus(CurrentAdminId, Now);
        }

        var audit = Audit(UpdatedAction, user.Id, oldValues, Snapshot(user));
        db.AuditLogs.Add(audit);
        // Oturumlar aynı kaydetmede kapanır: kullanıcı pasif olup oturumu açık kalmasın.
        var sessions = endSessions
            ? await db.RefreshTokens.Where(t => t.UserId == id && t.RevokedAt == null).ToListAsync(cancellationToken)
            : [];
        sessions.ForEach(t => t.RevokedAt = Now);
        await RegistrationSupport.SaveAsync(db, DuplicateEmailMessage, cancellationToken, [user, audit, .. sessions]);
        await LoadNamesAsync(user, cancellationToken);
        return ToDto(user, Now);
    }

    /// <summary>Yeni şifre verir, kilidi açar ve açık oturumları kapatır.</summary>
    public async Task ResetPasswordAsync(int id, ResetPasswordInput input, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(input);
        await RegistrationSupport.ValidateAsync(passwordValidator, input, cancellationToken);
        var email = await db.Users.Where(u => u.Id == id).Select(u => u.Email).SingleOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);
        EnsureNotGuessable(nameof(input.NewPassword), input.NewPassword, email);

        var hash = passwordHasher.Hash(input.NewPassword);
        // Tek işlem: şifre değişip eski oturumlar açık kalmasın.
        await db.ExecuteInTransactionAsync(async () =>
        {
            db.ClearTracking();
            await db.Users.Where(u => u.Id == id).ExecuteUpdateAsync(s => s
                .SetProperty(u => u.PasswordHash, hash)
                .SetProperty(u => u.FailedLoginCount, 0)
                .SetProperty(u => u.LockoutEnd, (DateTime?)null), cancellationToken);
            await db.RevokeAllRefreshTokensAsync(id, Now, cancellationToken);
            db.AuditLogs.Add(Audit(PasswordResetAction, id, null, null));
            await db.SaveChangesAsync(cancellationToken);
        }, cancellationToken);
    }

    internal static void EnsureNotGuessable(string property, string password, string email)
    {
        if (PasswordPolicy.Problem(password, email) is { } problem)
        {
            throw RegistrationSupport.Invalid(property, problem);
        }
    }

    private async Task EnsureCustomerExistsAsync(int? customerId, CancellationToken cancellationToken)
    {
        if (customerId is { } cid && !await db.Customers.AnyAsync(c => c.Id == cid, cancellationToken))
        {
            throw RegistrationSupport.Invalid("CustomerId", "Seçilen müşteri bulunamadı.");
        }
    }

    private static UserDto ToDto(User u, DateTime now) => new(
        u.Id, u.Email, u.FullName, u.Role.ToString(), u.CustomerId, u.Customer?.Title, u.IsActive, u.LockoutEnd > now, u.CreatedAt, u.RowVersion,
        u.CanChangeOrderStatus, u.OrderStatusGrantedByUser?.FullName,
        u.OrderStatusGrantedAt is { } at ? DateTime.SpecifyKind(at, DateTimeKind.Utc) : null);

    /// <summary>Yanıtta gösterilen adlar: bayinin müşterisi ve izni veren yönetici.</summary>
    private async Task LoadNamesAsync(User user, CancellationToken cancellationToken)
    {
        await db.Entry(user).Reference(u => u.Customer).LoadAsync(cancellationToken);
        await db.Entry(user).Reference(u => u.OrderStatusGrantedByUser).LoadAsync(cancellationToken);
    }

    private static object Snapshot(User u) => new { Role = u.Role.ToString(), u.IsActive, u.CustomerId, u.CanChangeOrderStatus, u.OrderStatusGrantedByUserId };

    private AuditLog Audit(string action, int userId, object? oldValues, object? newValues) => new()
    {
        UserId = currentUser.UserId,
        Action = action,
        Entity = nameof(User),
        EntityId = userId.ToString(CultureInfo.InvariantCulture),
        OldValues = oldValues is null ? null : JsonSerializer.Serialize(oldValues),
        NewValues = newValues is null ? null : JsonSerializer.Serialize(newValues),
        Ip = currentUser.IpAddress,
    };

    private int CurrentAdminId => currentUser.UserId
        ?? throw new InvalidOperationException("İzni veren yönetici belirlenemedi.");

    private DateTime Now => timeProvider.GetUtcNow().UtcDateTime;
}
