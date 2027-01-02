using System.Globalization;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using Microsoft.Extensions.Options;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;

namespace KatalogSiparis.Infrastructure.Identity;

/// <summary>
/// Kısa ömürlü JWT (varsayılan 15 dk, HMAC-SHA256) ve rastgele refresh token üretir.
/// Refresh token 32 rastgele bayttır (tahmin edilemez); veritabanında SHA-256 hash'i tutulur.
/// Yüksek entropili rastgele değer için yavaş hash (PBKDF2) gerekmez.
/// </summary>
public sealed class JwtTokenService(IOptions<JwtOptions> options, TimeProvider timeProvider) : ITokenService
{
    private readonly JwtOptions _options = options.Value;
    private readonly JsonWebTokenHandler _handler = new();

    public TimeSpan MaxSessionLifetime => TimeSpan.FromDays(_options.SessionDays);

    public AccessToken CreateAccessToken(User user, Guid sessionId)
    {
        ArgumentNullException.ThrowIfNull(user);
        var now = timeProvider.GetUtcNow().UtcDateTime;
        var expires = now.AddMinutes(_options.AccessTokenMinutes);

        var claims = new List<Claim>
        {
            new(AppClaims.UserId, user.Id.ToString(CultureInfo.InvariantCulture)),
            new(AppClaims.Role, user.Role.ToString()),
            new(AppClaims.Name, user.FullName),
            new(AppClaims.SessionId, sessionId.ToString("N")),
            new(AppClaims.TokenId, Guid.NewGuid().ToString("N")),
        };
        if (user.CustomerId is { } customerId)
        {
            claims.Add(new(AppClaims.CustomerId, customerId.ToString(CultureInfo.InvariantCulture)));
        }

        var token = _handler.CreateToken(new SecurityTokenDescriptor
        {
            Issuer = _options.Issuer,
            Audience = _options.Audience,
            Subject = new ClaimsIdentity(claims),
            IssuedAt = now,
            NotBefore = now,
            Expires = expires,
            SigningCredentials = new SigningCredentials(
                new SymmetricSecurityKey(_options.KeyBytes), SecurityAlgorithms.HmacSha256),
        });
        return new AccessToken(token, expires);
    }

    public NewRefreshToken CreateRefreshToken()
    {
        var token = Base64UrlEncoder.Encode(RandomNumberGenerator.GetBytes(32));
        var expires = timeProvider.GetUtcNow().UtcDateTime.AddDays(_options.RefreshTokenDays);
        return new NewRefreshToken(token, HashRefreshToken(token), expires);
    }

    public string HashRefreshToken(string token)
    {
        ArgumentNullException.ThrowIfNull(token);
        return Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(token)));
    }
}
