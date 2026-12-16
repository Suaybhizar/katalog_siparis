namespace KatalogSiparis.Infrastructure.Persistence.Seed;

/// <summary>
/// Seed kullanıcılarının şifreleri. Yalnızca user-secrets veya ortam değişkeninden gelir,
/// repoya yazılmaz.
/// </summary>
public sealed class SeedOptions
{
    public const string SectionName = "Seed";

    public string? AdminPassword { get; set; }
    public string? DefaultUserPassword { get; set; }
}
