namespace KatalogSiparis.Application.Common.Exceptions;

/// <summary>
/// Veritabanındaki benzersiz indeks ihlali. Infrastructure, sağlayıcıya özgü hatayı bu türe çevirir;
/// böylece Application katmanı SQL Server'a bağımlı olmaz. Asıl kontrol kodda yapılır, indeks son güvenlik ağıdır (D-024).
/// </summary>
public sealed class UniqueConstraintException : Exception
{
    public UniqueConstraintException(string message, Exception innerException) : base(message, innerException) { }

    public UniqueConstraintException(string message) : base(message) { }

    public UniqueConstraintException() : base("Benzersiz indeks ihlali.") { }
}
