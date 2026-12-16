namespace KatalogSiparis.Application.Common.Interfaces;

public interface IPasswordHasher
{
    string Hash(string password);
    PasswordVerification Verify(string hash, string password);
}

public enum PasswordVerification
{
    Failed,
    Success,

    /// <summary>Şifre doğru ama hash eski parametrelerle; yeni hash yazılmalı.</summary>
    SuccessRehashNeeded,
}
