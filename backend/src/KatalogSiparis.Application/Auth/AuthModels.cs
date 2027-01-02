using FluentValidation;
using KatalogSiparis.Application.Users;

namespace KatalogSiparis.Application.Auth;

public sealed record LoginInput(string Email, string Password);

public sealed record RefreshInput(string RefreshToken);

/// <summary>Kullanıcının kendi şifresini değiştirmesi; mevcut şifre yeniden istenir.</summary>
public sealed record ChangePasswordInput(string CurrentPassword, string NewPassword);

/// <summary>Giriş ve yenileme yanıtı. Tarihler UTC.</summary>
public sealed record AuthResult(
    string AccessToken,
    DateTime AccessTokenExpiresAt,
    string RefreshToken,
    DateTime RefreshTokenExpiresAt,
    UserSummary User);

/// <summary>Oturumdaki kullanıcı. Şifre hash'i, kilit bilgisi gibi alanlar dışarı çıkmaz.</summary>
public sealed record UserSummary(int Id, string Email, string FullName, string Role, int? CustomerId);

/// <summary>Hesap kilitleme kuralı (CLAUDE.md §8): art arda başarısız denemeden sonra geçici kilit.</summary>
public sealed record LockoutPolicy(int MaxFailedAttempts, TimeSpan Duration)
{
    public static LockoutPolicy Default { get; } = new(5, TimeSpan.FromMinutes(15));
}

internal sealed class LoginInputValidator : AbstractValidator<LoginInput>
{
    public LoginInputValidator()
    {
        RuleFor(x => x.Email).NotEmpty().WithMessage("E-posta zorunludur.")
            .MaximumLength(256).WithMessage("E-posta en fazla 256 karakter olabilir.");
        RuleFor(x => x.Password).NotEmpty().WithMessage("Şifre zorunludur.")
            .MaximumLength(200).WithMessage("Şifre en fazla 200 karakter olabilir.");
    }
}

internal sealed class ChangePasswordInputValidator : AbstractValidator<ChangePasswordInput>
{
    public ChangePasswordInputValidator()
    {
        RuleFor(x => x.CurrentPassword).NotEmpty().WithMessage("Mevcut şifre zorunludur.")
            .MaximumLength(200).WithMessage("Şifre en fazla 200 karakter olabilir.");
        RuleFor(x => x.NewPassword).StrongPassword()
            .NotEqual(x => x.CurrentPassword).WithMessage("Yeni şifre mevcut şifreden farklı olmalıdır.");
    }
}

internal sealed class RefreshInputValidator : AbstractValidator<RefreshInput>
{
    public RefreshInputValidator() =>
        RuleFor(x => x.RefreshToken).NotEmpty().WithMessage("Yenileme anahtarı zorunludur.")
            .MaximumLength(200).WithMessage("Yenileme anahtarı geçersiz.");
}
