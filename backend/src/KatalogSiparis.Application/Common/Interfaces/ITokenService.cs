using KatalogSiparis.Domain.Entities;

namespace KatalogSiparis.Application.Common.Interfaces;

/// <summary>Access token (JWT) ve refresh token üretimi. Refresh token veritabanına yalnızca hash olarak yazılır.</summary>
public interface ITokenService
{
    /// <summary>Girişten sonra en uzun oturum süresi; yenileme bunu aşamaz.</summary>
    TimeSpan MaxSessionLifetime { get; }

    AccessToken CreateAccessToken(User user, Guid sessionId);

    /// <summary>Yeni refresh token: istemciye giden düz değer ve veritabanına yazılacak hash.</summary>
    NewRefreshToken CreateRefreshToken();

    /// <summary>İstemciden gelen refresh token'ın veritabanında aranacak hash'i.</summary>
    string HashRefreshToken(string token);
}

/// <param name="ExpiresAt">UTC.</param>
public sealed record AccessToken(string Token, DateTime ExpiresAt);

/// <param name="ExpiresAt">UTC.</param>
public sealed record NewRefreshToken(string Token, string Hash, DateTime ExpiresAt);
