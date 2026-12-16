namespace KatalogSiparis.Application.Common.Exceptions;

/// <summary>Kimlik doğru ama bu kayda erişim yok (nesne bazlı yetki); API bunu 403 ProblemDetails olarak döner.</summary>
public sealed class ForbiddenException : Exception
{
    public ForbiddenException(string message) : base(message) { }

    public ForbiddenException(string message, Exception innerException) : base(message, innerException) { }

    public ForbiddenException() : base("Bu işlem için yetkiniz yok.") { }
}
