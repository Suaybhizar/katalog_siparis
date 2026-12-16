using System.Security.Claims;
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
    }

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
