using KatalogSiparis.Application.Common.Interfaces;

namespace KatalogSiparis.Infrastructure.Identity;

/// <summary>Kimlik doğrulama gelene kadar (Faz 2) ve arka plan işlerinde kullanılır.</summary>
public sealed class SystemCurrentUser : ICurrentUser
{
    public int? UserId => null;
    public string Name => "system";
}
