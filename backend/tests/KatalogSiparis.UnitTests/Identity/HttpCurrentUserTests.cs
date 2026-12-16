using System.Security.Claims;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Identity;
using Microsoft.AspNetCore.Http;

namespace KatalogSiparis.UnitTests.Identity;

public sealed class HttpCurrentUserTests
{
    [Fact]
    public void Authenticated_request_uses_user_id_from_token()
    {
        var context = new DefaultHttpContext
        {
            User = new ClaimsPrincipal(new ClaimsIdentity([new Claim(AppClaims.UserId, "12")], authenticationType: "Bearer")),
        };

        var user = new HttpCurrentUser(new HttpContextAccessor { HttpContext = context });

        user.UserId.Should().Be(12);
        user.Name.Should().Be("user:12");
        user.Role.Should().BeNull();
        user.CustomerId.Should().BeNull();
    }

    [Fact]
    public void Dealer_token_exposes_role_and_customer()
    {
        var user = For(new Claim(AppClaims.UserId, "7"), new Claim(AppClaims.Role, "Dealer"), new Claim(AppClaims.CustomerId, "4"));

        user.Role.Should().Be(UserRole.Dealer);
        user.CustomerId.Should().Be(4);
    }

    [Theory]
    [InlineData("4")]
    [InlineData("dealer")]
    [InlineData("Kral")]
    [InlineData("")]
    public void Role_must_be_an_exact_role_name(string value) =>
        For(new Claim(AppClaims.Role, value)).Role.Should().BeNull();

    [Theory]
    [InlineData("-1")]
    [InlineData("abc")]
    [InlineData(" 4")]
    public void Malformed_customer_id_is_ignored(string value) =>
        For(new Claim(AppClaims.CustomerId, value)).CustomerId.Should().BeNull();

    [Fact]
    public void Unauthenticated_identity_exposes_no_role_or_customer()
    {
        var context = new DefaultHttpContext
        {
            User = new ClaimsPrincipal(new ClaimsIdentity([new Claim(AppClaims.Role, "Admin"), new Claim(AppClaims.CustomerId, "4")])),
        };
        var user = new HttpCurrentUser(new HttpContextAccessor { HttpContext = context });

        user.Role.Should().BeNull();
        user.CustomerId.Should().BeNull();
    }

    private static HttpCurrentUser For(params Claim[] claims) =>
        new(new HttpContextAccessor
        {
            HttpContext = new DefaultHttpContext { User = new ClaimsPrincipal(new ClaimsIdentity(claims, authenticationType: "Bearer")) },
        });

    [Fact]
    public void Anonymous_request_is_system() =>
        Assert(new DefaultHttpContext());

    [Fact]
    public void No_request_is_system() =>
        Assert(null);

    [Fact]
    public void Unauthenticated_identity_with_claim_is_still_system() =>
        Assert(new DefaultHttpContext
        {
            User = new ClaimsPrincipal(new ClaimsIdentity([new Claim(AppClaims.UserId, "12")])),
        });

    private static void Assert(HttpContext? context)
    {
        var user = new HttpCurrentUser(new HttpContextAccessor { HttpContext = context });
        user.UserId.Should().BeNull();
        user.Name.Should().Be(HttpCurrentUser.SystemName);
    }
}
