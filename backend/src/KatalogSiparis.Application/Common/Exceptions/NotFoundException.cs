namespace KatalogSiparis.Application.Common.Exceptions;

/// <summary>Kayıt yok (veya kullanıcının görmesine izin yok); API bunu 404 ProblemDetails olarak döner.</summary>
public sealed class NotFoundException : Exception
{
    public NotFoundException(string message) : base(message) { }

    public NotFoundException(string message, Exception innerException) : base(message, innerException) { }

    public NotFoundException() : base("Kayıt bulunamadı.") { }
}
