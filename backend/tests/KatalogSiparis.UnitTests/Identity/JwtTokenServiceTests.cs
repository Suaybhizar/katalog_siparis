using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Identity;
using Microsoft.Extensions.Options;
using Microsoft.Extensions.Time.Testing;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;

namespace KatalogSiparis.UnitTests.Identity;

public sealed class JwtTokenServiceTests
{
    private static readonly DateTimeOffset Now = new(2026, 12, 16, 9, 0, 0, TimeSpan.Zero);

    private static readonly Guid SessionId = Guid.NewGuid();

    private readonly JwtOptions _options = new() { Key = new string('k', 48), Issuer = "test-issuer", Audience = "test-audience" };
    private readonly FakeTimeProvider _time = new(Now);
    private readonly JwtTokenService _service;

    public JwtTokenServiceTests() => _service = new JwtTokenService(Options.Create(_options), _time);

    [Fact]
    public async Task Access_token_is_signed_short_lived_and_carries_role_claims()
    {
        var user = User(12, UserRole.SalesRep);

        var token = _service.CreateAccessToken(user, SessionId);

        token.ExpiresAt.Should().Be(Now.UtcDateTime.AddMinutes(15));
        var result = await new JsonWebTokenHandler().ValidateTokenAsync(token.Token, new TokenValidationParameters
        {
            ValidIssuer = "test-issuer",
            ValidAudience = "test-audience",
            IssuerSigningKey = new SymmetricSecurityKey(System.Text.Encoding.UTF8.GetBytes(_options.Key)),
            ValidateLifetime = false,
        });
        result.IsValid.Should().BeTrue();
        result.Claims[AppClaims.UserId].Should().Be("12");
        result.Claims[AppClaims.Role].Should().Be("SalesRep");
        result.Claims.Should().NotContainKey(AppClaims.CustomerId);
        result.Claims.Should().ContainKey(AppClaims.TokenId);
        result.Claims[AppClaims.SessionId].Should().Be(SessionId.ToString("N"));
    }

    [Fact]
    public void Dealer_token_carries_customer_id()
    {
        var user = User(7, UserRole.Dealer);
        user.CustomerId = 3;

        var token = new JsonWebToken(_service.CreateAccessToken(user, SessionId).Token);

        token.GetClaim(AppClaims.CustomerId).Value.Should().Be("3");
    }

    [Fact]
    public async Task Token_signed_with_another_key_is_rejected()
    {
        var token = _service.CreateAccessToken(User(1, UserRole.Admin), SessionId);

        var result = await new JsonWebTokenHandler().ValidateTokenAsync(token.Token, new TokenValidationParameters
        {
            ValidIssuer = "test-issuer",
            ValidAudience = "test-audience",
            IssuerSigningKey = new SymmetricSecurityKey(System.Text.Encoding.UTF8.GetBytes(new string('x', 48))),
            ValidateLifetime = false,
        });

        result.IsValid.Should().BeFalse();
    }

    [Fact]
    public void Refresh_tokens_are_random_and_stored_only_as_hash()
    {
        var first = _service.CreateRefreshToken();
        var second = _service.CreateRefreshToken();

        first.Token.Should().NotBe(second.Token);
        first.Hash.Should().NotBe(first.Token);
        first.Hash.Should().HaveLength(64, "SHA-256 onaltılık");
        _service.HashRefreshToken(first.Token).Should().Be(first.Hash);
        first.ExpiresAt.Should().Be(Now.UtcDateTime.AddDays(14));
    }

    [Theory]
    [InlineData("")]
    [InlineData("kisa-anahtar")]
    [InlineData("31-bayt-uzunlugunda-anahtar-xxx")]
    public void Short_key_is_invalid(string key) =>
        new JwtOptions { Key = key }.IsValid.Should().BeFalse();

    [Fact]
    public void Key_of_32_bytes_is_valid() =>
        new JwtOptions { Key = new string('a', 32) }.IsValid.Should().BeTrue();

    private static User User(int id, UserRole role) => new()
    {
        Id = id,
        Email = "kullanici@ornek.com",
        FullName = "Deneme Kullanıcı",
        PasswordHash = "x",
        Role = role,
    };
}
