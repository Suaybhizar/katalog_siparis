using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Customers;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;

namespace KatalogSiparis.UnitTests.Application;

public sealed class CustomerAccessTests
{
    private const int RepId = 7;
    private const int OtherRepId = 8;

    private static readonly Customer[] Customers =
    [
        new() { Id = 1, Code = "M1", Title = "Bir", SalesRepUserId = RepId },
        new() { Id = 2, Code = "M2", Title = "İki", SalesRepUserId = OtherRepId },
        new() { Id = 3, Code = "M3", Title = "Üç" },
    ];

    private sealed record User(UserRole? Role, int? UserId = null, int? CustomerId = null) : ICurrentUser
    {
        public string Name => "test";
        public string? IpAddress => null;
    }

    private static int[] VisibleIds(ICurrentUser user) =>
        [.. CustomerAccess.Scope(Customers.AsQueryable(), user).Select(c => c.Id).Order()];

    [Theory]
    [InlineData(UserRole.Admin)]
    [InlineData(UserRole.Staff)]
    public void Admin_and_staff_see_all_customers(UserRole role) =>
        VisibleIds(new User(role, UserId: 1)).Should().Equal(1, 2, 3);

    [Fact]
    public void Sales_rep_sees_only_assigned_customers() =>
        VisibleIds(new User(UserRole.SalesRep, UserId: RepId)).Should().Equal(1);

    [Fact]
    public void Sales_rep_without_assignment_sees_nothing() =>
        VisibleIds(new User(UserRole.SalesRep, UserId: 99)).Should().BeEmpty();

    [Fact]
    public void Dealer_sees_only_own_customer() =>
        VisibleIds(new User(UserRole.Dealer, UserId: 50, CustomerId: 2)).Should().Equal(2);

    [Fact]
    public void Dealer_without_customer_sees_nothing() =>
        VisibleIds(new User(UserRole.Dealer, UserId: 50)).Should().BeEmpty();

    [Fact]
    public void Sales_rep_without_user_id_sees_nothing() =>
        VisibleIds(new User(UserRole.SalesRep)).Should().BeEmpty();

    [Fact]
    public void Anonymous_or_system_sees_nothing() =>
        VisibleIds(new User(null)).Should().BeEmpty();

    [Fact]
    public void Every_role_has_an_explicit_rule()
    {
        // Yeni bir rol eklenirse bu test hatırlatır: kural CustomerAccess'e yazılmadan rol hiçbir şey görmez.
        Enum.GetValues<UserRole>().Should().BeEquivalentTo(
            [UserRole.Admin, UserRole.Staff, UserRole.SalesRep, UserRole.Dealer]);
    }
}
