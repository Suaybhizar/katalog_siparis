namespace KatalogSiparis.Application.Common.Exceptions;

/// <summary>Kimlik doğrulanamadı; API bunu 401 ProblemDetails olarak döner. Mesaj kullanıcıya gösterilir, ayrıntı vermez.</summary>
public sealed class AuthenticationFailedException : Exception
{
    public AuthenticationFailedException(string message) : base(message) { }

    public AuthenticationFailedException(string message, Exception innerException) : base(message, innerException) { }

    public AuthenticationFailedException() : base(Auth.AuthService.InvalidCredentialsMessage) { }
}
