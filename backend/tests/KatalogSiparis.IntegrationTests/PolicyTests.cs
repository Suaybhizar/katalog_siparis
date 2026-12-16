using System.Net;
using KatalogSiparis.Api.Auth;
using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.IntegrationTests;

/// <summary>Rol politikalarının hangi rolleri kapsadığı (CLAUDE.md §4, D-028).</summary>
[Collection(ApiTestGroup.Name)]
public sealed class PolicyTests(ApiFactory factory)
{
    [Theory]
    [InlineData(UserRole.Admin, HttpStatusCode.OK)]
    [InlineData(UserRole.Staff, HttpStatusCode.OK)] // Personel tüm müşteriler adına sipariş girer (kullanıcı kararı)
    [InlineData(UserRole.SalesRep, HttpStatusCode.OK)]
    [InlineData(UserRole.Dealer, HttpStatusCode.Forbidden)] // bayi yalnızca görüntüler
    public async Task CanPlaceOrders_allows_admin_staff_salesrep_and_forbids_dealer(UserRole role, HttpStatusCode expected)
    {
        using var client = await factory.CreateClientAsAsync(role);

        (await client.GetAsync($"{ApiFactory.PolicyPath}/{Policies.CanPlaceOrders}")).StatusCode.Should().Be(expected);
    }

    [Theory]
    [InlineData(UserRole.Admin, HttpStatusCode.OK)]
    [InlineData(UserRole.Staff, HttpStatusCode.OK)]
    [InlineData(UserRole.SalesRep, HttpStatusCode.Forbidden)]
    [InlineData(UserRole.Dealer, HttpStatusCode.Forbidden)]
    public async Task StaffOrAdmin_allows_only_admin_and_staff(UserRole role, HttpStatusCode expected)
    {
        using var client = await factory.CreateClientAsAsync(role);

        (await client.GetAsync($"{ApiFactory.PolicyPath}/{Policies.StaffOrAdmin}")).StatusCode.Should().Be(expected);
    }

    [Theory]
    [InlineData(UserRole.Admin, HttpStatusCode.OK)]
    [InlineData(UserRole.Staff, HttpStatusCode.Forbidden)]
    [InlineData(UserRole.SalesRep, HttpStatusCode.Forbidden)]
    [InlineData(UserRole.Dealer, HttpStatusCode.Forbidden)]
    public async Task AdminOnly_allows_only_admin(UserRole role, HttpStatusCode expected)
    {
        using var client = await factory.CreateClientAsAsync(role);

        (await client.GetAsync($"{ApiFactory.PolicyPath}/{Policies.AdminOnly}")).StatusCode.Should().Be(expected);
    }

    [Theory]
    [InlineData(Policies.AdminOnly)]
    [InlineData(Policies.StaffOrAdmin)]
    [InlineData(Policies.CanPlaceOrders)]
    public async Task Policies_without_token_return_401(string policy)
    {
        using var client = factory.CreateClient();

        (await client.GetAsync($"{ApiFactory.PolicyPath}/{policy}")).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }
}
