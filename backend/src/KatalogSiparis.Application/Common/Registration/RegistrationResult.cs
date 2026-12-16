namespace KatalogSiparis.Application.Common.Registration;

/// <summary>Ekleme sonucu: yeni kayıt mı açıldı, yoksa silinmiş kayıt mı geri getirildi.</summary>
public sealed record RegistrationResult<T>(T Entity, bool Restored);
