using FluentValidation;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Domain.Orders;

namespace KatalogSiparis.Application.Users;

/// <summary>Kullanıcı ekleme. Yalnızca izinli alanlar (mass assignment yok); kilit, sayaç gibi alanlar dışarıdan gelmez.</summary>
public sealed record CreateUserInput(string Email, string Password, string FullName, UserRole Role, int? CustomerId = null,
    bool? CanChangeOrderStatus = null)
    : IUserProfileInput;

/// <summary>Kullanıcı güncelleme. E-posta ve şifre burada değişmez. <see cref="RowVersion"/> okunan sürüm (eşzamanlılık).
/// <see cref="CanChangeOrderStatus"/> gönderilmezse izin olduğu gibi kalır (rol değişirse düşer).</summary>
public sealed record UpdateUserInput(string FullName, UserRole Role, int? CustomerId, bool IsActive, byte[] RowVersion,
    bool? CanChangeOrderStatus = null)
    : IUserProfileInput;

/// <summary>Ekleme ve güncellemede ortak alanlar; kuralları tek yerde.</summary>
public interface IUserProfileInput
{
    string FullName { get; }
    UserRole Role { get; }
    int? CustomerId { get; }

    /// <summary>Sipariş durumunu değiştirme izni (D-057); izni veren ve tarih sunucuda yazılır.</summary>
    bool? CanChangeOrderStatus { get; }
}

public sealed record ResetPasswordInput(string NewPassword);

/// <summary>
/// Yönetim ekranı için kullanıcı. Şifre hash'i ve sayaçlar dışarı çıkmaz. <paramref name="CustomerTitle"/> bayinin
/// müşterisinin unvanıdır: ekran adı göstermek için kişisel veri içeren müşteri ayrıntısını açmasın (KVKK).
/// </summary>
public sealed record UserDto(
    int Id,
    string Email,
    string FullName,
    string Role,
    int? CustomerId,
    string? CustomerTitle,
    bool IsActive,
    bool IsLockedOut,
    DateTime CreatedAt,
    byte[] RowVersion,
    bool CanChangeOrderStatus = false,
    string? OrderStatusGrantedByName = null,
    DateTime? OrderStatusGrantedAt = null);

internal static class UserRules
{
    public const int MinPasswordLength = 10;

    public static IRuleBuilderOptions<T, string> StrongPassword<T>(this IRuleBuilder<T, string> rule) =>
        rule.NotEmpty().WithMessage("Şifre zorunludur.")
            .MinimumLength(MinPasswordLength).WithMessage($"Şifre en az {MinPasswordLength} karakter olmalıdır.")
            .MaximumLength(200).WithMessage("Şifre en fazla 200 karakter olabilir.")
            .Must(p => string.IsNullOrEmpty(p) || PasswordPolicy.Problem(p) is null).WithMessage(PasswordPolicy.TooCommonMessage);
}

internal sealed class UserProfileInputValidator : AbstractValidator<IUserProfileInput>
{
    public UserProfileInputValidator()
    {
        RuleFor(x => x.FullName).NotEmpty().WithMessage("Ad soyad zorunludur.")
            .MaximumLength(200).WithMessage("Ad soyad en fazla 200 karakter olabilir.");
        RuleFor(x => x.Role).IsInEnum().WithMessage("Rol geçersiz.");
        RuleFor(x => x.CustomerId).NotNull().WithMessage("Bayi kullanıcısı bir müşteriye bağlanmalıdır.")
            .When(x => x.Role == UserRole.Dealer);
        RuleFor(x => x.CustomerId).Null().WithMessage("Yalnızca bayi kullanıcıları bir müşteriye bağlanır.")
            .When(x => x.Role != UserRole.Dealer);
        RuleFor(x => x.CanChangeOrderStatus).NotEqual(true)
            .WithMessage("Sipariş durumu izni yalnızca Personel ve Satış Temsilcisine verilir.")
            .When(x => !OrderWorkflow.CanHoldPermission(x.Role));
    }
}

internal sealed class CreateUserInputValidator : AbstractValidator<CreateUserInput>
{
    public CreateUserInputValidator()
    {
        RuleFor(x => x.Email).NotEmpty().WithMessage("E-posta zorunludur.")
            .MaximumLength(256).WithMessage("E-posta en fazla 256 karakter olabilir.")
            .EmailAddress().WithMessage("E-posta adresi geçersiz.");
        RuleFor(x => x.Password).StrongPassword();
        RuleFor(x => x.Password)
            .Must((x, password) => string.IsNullOrEmpty(password) || PasswordPolicy.Problem(password, x.Email) != PasswordPolicy.ContainsEmailMessage)
            .WithMessage(PasswordPolicy.ContainsEmailMessage);
        Include(new UserProfileInputValidator());
    }
}

internal sealed class UpdateUserInputValidator : AbstractValidator<UpdateUserInput>
{
    public UpdateUserInputValidator()
    {
        Include(new UserProfileInputValidator());
        RuleFor(x => x.RowVersion).NotEmpty().WithMessage("Kayıt sürümü (rowVersion) zorunludur.");
    }
}

internal sealed class ResetPasswordInputValidator : AbstractValidator<ResetPasswordInput>
{
    public ResetPasswordInputValidator() => RuleFor(x => x.NewPassword).StrongPassword();
}
