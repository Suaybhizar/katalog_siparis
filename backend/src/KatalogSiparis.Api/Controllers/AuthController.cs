using KatalogSiparis.Api.Auth;
using KatalogSiparis.Application.Auth;
using KatalogSiparis.Application.Common.Exceptions;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace KatalogSiparis.Api.Controllers;

/// <summary>
/// Giriş, token yenileme, çıkış. Kayıt yok: kullanıcıları yalnızca admin ekler (/api/v1/users).
/// Web istemcisi "X-Session-Mode: cookie" gönderir: refresh token gövdede değil HttpOnly çerezde taşınır (D-054).
/// </summary>
public sealed class AuthController(AuthService auth, RefreshCookie cookie) : ApiControllerBase
{
    /// <summary>E-posta ve şifreyle giriş. Hatalı bilgide sebep söylenmez; art arda hatada hesap geçici kilitlenir.</summary>
    [HttpPost("login")]
    [AllowAnonymous]
    [EnableRateLimiting(RateLimits.Login)]
    [ProducesResponseType<AuthResult>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status429TooManyRequests)]
    public async Task<IActionResult> Login(LoginInput input, CancellationToken cancellationToken)
    {
        var useCookie = cookie.IsRequested(Request);
        return Session(await auth.LoginAsync(input, cancellationToken), useCookie);
    }

    /// <summary>Refresh token'ı yenisiyle değiştirir ve yeni access token verir. Eski refresh token bir daha kullanılamaz.</summary>
    [HttpPost("refresh")]
    [AllowAnonymous]
    [EnableRateLimiting(RateLimits.Refresh)]
    [ProducesResponseType<AuthResult>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    public async Task<IActionResult> Refresh(RefreshInput input, CancellationToken cancellationToken)
    {
        var useCookie = cookie.IsRequested(Request);
        if (useCookie)
        {
            // 401'de çerez silinmez: başka bir sekme az önce yenilediyse tarayıcıda artık yeni çerez vardır (D-029).
            input = new RefreshInput(RefreshCookie.Read(Request)
                ?? throw new AuthenticationFailedException(AuthService.SessionExpiredMessage));
        }
        return Session(await auth.RefreshAsync(input, cancellationToken), useCookie);
    }

    /// <summary>Refresh token'ı iptal eder. Access token süresi dolmuş olsa da çağrılabilir.</summary>
    [HttpPost("logout")]
    [AllowAnonymous]
    [EnableRateLimiting(RateLimits.Refresh)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    public async Task<IActionResult> Logout(RefreshInput input, CancellationToken cancellationToken)
    {
        var useCookie = cookie.IsRequested(Request);
        await auth.LogoutAsync(useCookie ? new RefreshInput(RefreshCookie.Read(Request) ?? "") : input, cancellationToken);
        if (useCookie)
        {
            cookie.Delete(Response);
        }
        return NoContent();
    }

    /// <summary>Oturumdaki kullanıcının kendi şifresi. Diğer oturumları kapanır. Mevcut şifre yanlışsa 400.</summary>
    [HttpPost("password")]
    [EnableRateLimiting(RateLimits.Login)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status429TooManyRequests)]
    public async Task<IActionResult> ChangePassword(ChangePasswordInput input, CancellationToken cancellationToken)
    {
        await auth.ChangePasswordAsync(input, cancellationToken);
        return NoContent();
    }

    /// <summary>Oturumdaki kullanıcı.</summary>
    [HttpGet("me")]
    [ProducesResponseType<UserSummary>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status401Unauthorized)]
    public Task<UserSummary> Me(CancellationToken cancellationToken) =>
        auth.GetCurrentAsync(cancellationToken);

    private OkObjectResult Session(AuthResult result, bool useCookie) =>
        useCookie ? Ok(cookie.Write(Response, result)) : Ok(result);
}
