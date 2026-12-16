namespace KatalogSiparis.Application.Common.Exceptions;

/// <summary>İstek mevcut kayıtlarla çakışıyor; API bunu 409 ProblemDetails olarak döner. Mesaj kullanıcıya gösterilir.</summary>
public sealed class ConflictException : Exception
{
    public ConflictException(string message) : base(message) { }

    public ConflictException(string message, Exception innerException) : base(message, innerException) { }

    public ConflictException() : base("Kayıt mevcut verilerle çakışıyor.") { }
}
