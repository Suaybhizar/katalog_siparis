using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Unicode;
using FluentValidation;
using FluentValidation.Results;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Common.Registration;

/// <summary>Ürün ve müşteri kayıt servislerinin ortak adımları (D-024).</summary>
internal static class RegistrationSupport
{
    public const string RestoredAction = "Geri getirildi";
    public const string ConcurrencyMessage = "Kayıt başka bir işlemle değişti, lütfen tekrar deneyin.";

    // Denetim kaydında Türkçe karakterler kaçışsız ve okunur kalsın.
    private static readonly JsonSerializerOptions AuditJson = new()
    {
        Encoder = JavaScriptEncoder.Create(UnicodeRanges.All),
    };

    /// <summary>Denetim kaydı JSON'u (Türkçe karakterler okunur kalır).</summary>
    public static string ToAuditJson(object value) => JsonSerializer.Serialize(value, AuditJson);

    public static async Task ValidateAsync<T>(IValidator<T> validator, T input, CancellationToken cancellationToken)
    {
        var result = await validator.ValidateAsync(input, cancellationToken);
        if (!result.IsValid)
        {
            throw new ValidationException(result.Errors);
        }
    }

    public static ValidationException Invalid(string property, string message) =>
        new([new ValidationFailure(property, message)]);

    public static AuditLog RestoredAudit(ICurrentUser currentUser, string entity, int id, object oldValues, object newValues) =>
        new()
        {
            UserId = currentUser.UserId,
            Action = RestoredAction,
            Entity = entity,
            EntityId = id.ToString(System.Globalization.CultureInfo.InvariantCulture),
            OldValues = JsonSerializer.Serialize(oldValues, AuditJson),
            NewValues = JsonSerializer.Serialize(newValues, AuditJson),
            Ip = currentUser.IpAddress,
        };

    /// <summary>
    /// Kaydeder. Eşzamanlı bir istek aynı anahtarı araya sıkıştırdıysa indeks hatası, aynı kaydı değiştirdiyse
    /// RowVersion hatası 409'a çevrilir. Başarısızlıkta izlenen kayıtlar bırakılır; aynı DbContext'le devam edilebilir.
    /// </summary>
    public static async Task SaveAsync(
        IAppDbContext db, string duplicateMessage, CancellationToken cancellationToken, params object[] tracked)
    {
        try
        {
            await db.SaveChangesAsync(cancellationToken);
        }
        catch (UniqueConstraintException ex)
        {
            Detach(db, tracked);
            throw new ConflictException(duplicateMessage, ex);
        }
        catch (DbUpdateConcurrencyException ex)
        {
            Detach(db, tracked);
            throw new ConflictException(ConcurrencyMessage, ex);
        }
    }

    private static void Detach(IAppDbContext db, object[] tracked)
    {
        foreach (var entity in tracked)
        {
            db.Entry(entity).State = EntityState.Detached;
        }
    }
}
