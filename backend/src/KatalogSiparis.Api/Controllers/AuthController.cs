using KatalogSiparis.Api.Auth;
using KatalogSiparis.Application.Auth;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace KatalogSiparis.Api.Controllers;

/// <summary>Giriş, token yenileme, çıkış. Kayıt yok: kullanıcıları yalnızca admin ekler (/api/v1/users).</summary>
public sealed class AuthController(AuthService auth) : ApiControllerBase
{
    /// <summary>E-posta ve şifreyle giriş. Hatalı bilgide sebep söylenmez; art arda hatada hesap geçici kilitlenir.</summary>
    [HttpPost("login")]
    [AllowAnonymous]
    [EnableRateLimiting(RateLimits.Login)]
    [ProducesResponseType<AuthResult>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status429TooManyRequests)]
    public Task<AuthResult> Login(LoginInput input, CancellationToken cancellationToken) =>
        auth.LoginAsync(input, cancellationToken);

    /// <summary>Refresh token'ı yenisiyle değiştirir ve yeni access token verir. Eski refresh token bir daha kullanılamaz.</summary>
    [HttpPost("refresh")]
    [AllowAnonymous]
    [EnableRateLimiting(RateLimits.Refresh)]
    [ProducesResponseType<AuthResult>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status401Unauthorized)]
    public Task<AuthResult> Refresh(RefreshInput input, CancellationToken cancellationToken) =>
        auth.RefreshAsync(input, cancellationToken);

    /// <summary>Refresh token'ı iptal eder. Access token süresi dolmuş olsa da çağrılabilir.</summary>
    [HttpPost("logout")]
    [AllowAnonymous]
    [EnableRateLimiting(RateLimits.Refresh)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    public async Task<IActionResult> Logout(RefreshInput input, CancellationToken cancellationToken)
    {
        await auth.LogoutAsync(input, cancellationToken);
        return NoContent();
    }

    /// <summary>Oturumdaki kullanıcı.</summary>
    [HttpGet("me")]
    [ProducesResponseType<UserSummary>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status401Unauthorized)]
    public Task<UserSummary> Me(CancellationToken cancellationToken) =>
        auth.GetCurrentAsync(cancellationToken);
}
