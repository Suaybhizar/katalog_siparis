namespace KatalogSiparis.Infrastructure.Identity;

/// <summary>Access token'daki claim adları. Gelen claim'ler eşlenmez (MapInboundClaims = false), adlar aynen kalır.</summary>
public static class AppClaims
{
    public const string UserId = "sub";
    public const string Role = "role";
    public const string Name = "name";
    public const string CustomerId = "customer_id";
    public const string SessionId = "sid";
    public const string TokenId = "jti";
}
