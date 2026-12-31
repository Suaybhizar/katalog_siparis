using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Domain.Orders;

namespace KatalogSiparis.UnitTests.Domain;

public class OrderWorkflowTests
{
    private static readonly OrderStatus[] All = Enum.GetValues<OrderStatus>();

    /// <summary>Beklenen geçişlerin tamamı; burada olmayan her çift geçersiz.</summary>
    private static readonly HashSet<(OrderStatus From, OrderStatus To)> Valid =
    [
        (OrderStatus.Draft, OrderStatus.Submitted),
        (OrderStatus.Submitted, OrderStatus.Approved),
        (OrderStatus.Approved, OrderStatus.Preparing),
        (OrderStatus.Preparing, OrderStatus.Shipped),
        (OrderStatus.Shipped, OrderStatus.Delivered),
        (OrderStatus.Draft, OrderStatus.Cancelled),
        (OrderStatus.Submitted, OrderStatus.Cancelled),
        (OrderStatus.Approved, OrderStatus.Cancelled),
        (OrderStatus.Preparing, OrderStatus.Cancelled),
        (OrderStatus.Shipped, OrderStatus.Cancelled),
    ];

    [Fact]
    public void Transition_matrix_matches_the_business_rules_exactly()
    {
        foreach (var from in All)
        {
            foreach (var to in All)
            {
                OrderWorkflow.CanTransition(from, to).Should().Be(Valid.Contains((from, to)), $"{from} → {to}");
            }
        }
    }

    [Theory]
    [InlineData(OrderStatus.Delivered)]
    [InlineData(OrderStatus.Cancelled)]
    public void Delivered_and_cancelled_are_final(OrderStatus status) =>
        OrderWorkflow.NextStatuses(status).Should().BeEmpty();

    [Theory]
    [InlineData(UserRole.Admin, false)]
    [InlineData(UserRole.Staff, true)]
    [InlineData(UserRole.SalesRep, true)]
    public void Admin_and_permitted_users_can_make_exactly_the_valid_transitions_on_any_order(UserRole role, bool hasPermission)
    {
        foreach (var from in All)
        {
            foreach (var to in All)
            {
                foreach (var own in new[] { true, false })
                {
                    OrderWorkflow.IsAllowed(role, own, hasPermission, from, to)
                        .Should().Be(Valid.Contains((from, to)), $"{from} → {to}");
                }
            }
        }
    }

    [Theory]
    [InlineData(UserRole.Staff)]
    [InlineData(UserRole.SalesRep)]
    public void Without_permission_only_own_order_can_be_submitted_or_cancelled_before_approval(UserRole role)
    {
        HashSet<(OrderStatus, OrderStatus)> ownAllowed =
        [
            (OrderStatus.Draft, OrderStatus.Submitted),
            (OrderStatus.Draft, OrderStatus.Cancelled),
            (OrderStatus.Submitted, OrderStatus.Cancelled),
        ];
        foreach (var from in All)
        {
            foreach (var to in All)
            {
                OrderWorkflow.IsAllowed(role, createdByUser: true, hasPermission: false, from, to)
                    .Should().Be(ownAllowed.Contains((from, to)), $"{from} → {to}");
                OrderWorkflow.IsAllowed(role, createdByUser: false, hasPermission: false, from, to)
                    .Should().BeFalse($"başkasının {from} → {to}");
            }
        }
    }

    [Fact]
    public void Only_staff_and_sales_rep_can_hold_the_permission()
    {
        Enum.GetValues<UserRole>().Where(OrderWorkflow.CanHoldPermission)
            .Should().BeEquivalentTo([UserRole.Staff, UserRole.SalesRep]);
    }

    [Fact]
    public void Grant_keeps_the_first_granter_and_revoke_clears_it()
    {
        var first = new DateTime(2027, 1, 1, 9, 0, 0, DateTimeKind.Utc);
        var user = NewUser(UserRole.Staff);
        user.CanChangeOrderStatus.Should().BeFalse();

        user.GrantOrderStatus(1, first);
        user.GrantOrderStatus(2, first.AddDays(1));

        user.CanChangeOrderStatus.Should().BeTrue();
        user.OrderStatusGrantedByUserId.Should().Be(1);
        user.OrderStatusGrantedAt.Should().Be(first);

        user.RevokeOrderStatus();
        user.CanChangeOrderStatus.Should().BeFalse();
        user.OrderStatusGrantedAt.Should().BeNull();
    }

    [Theory]
    [InlineData(UserRole.Admin)]
    [InlineData(UserRole.Dealer)]
    public void Grant_is_rejected_for_other_roles(UserRole role)
    {
        var user = NewUser(role);

        var act = () => user.GrantOrderStatus(1, DateTime.UtcNow);

        act.Should().Throw<InvalidOperationException>();
        user.CanChangeOrderStatus.Should().BeFalse();
    }

    private static User NewUser(UserRole role) =>
        new() { Email = "a@katalog.local", PasswordHash = "x", FullName = "A", Role = role };

    [Fact]
    public void Dealer_can_only_cancel_a_submitted_order()
    {
        foreach (var from in All)
        {
            foreach (var to in All)
            {
                var expected = (from, to) == (OrderStatus.Submitted, OrderStatus.Cancelled);
                // Siparişi firma da girmiş olabilir; sonuç değişmez (D-044).
                // İzin bir şekilde gelse bile bayiye yetki katmaz.
                OrderWorkflow.IsAllowed(UserRole.Dealer, createdByUser: true, hasPermission: true, from, to).Should().Be(expected, $"{from} → {to}");
                OrderWorkflow.IsAllowed(UserRole.Dealer, createdByUser: false, hasPermission: false, from, to).Should().Be(expected, $"{from} → {to}");
            }
        }
    }

    [Fact]
    public void No_role_can_make_an_invalid_transition()
    {
        foreach (var role in Enum.GetValues<UserRole>())
        {
            OrderWorkflow.IsAllowed(role, true, true, OrderStatus.Delivered, OrderStatus.Cancelled).Should().BeFalse();
            OrderWorkflow.IsAllowed(role, true, true, OrderStatus.Draft, OrderStatus.Approved).Should().BeFalse();
        }
    }

    [Fact]
    public void Allowed_for_lists_buttons_per_role()
    {
        OrderWorkflow.AllowedFor(UserRole.Staff, false, false, OrderStatus.Submitted).Should().BeEmpty();
        OrderWorkflow.AllowedFor(UserRole.Staff, false, true, OrderStatus.Submitted)
            .Should().Equal(OrderStatus.Approved, OrderStatus.Cancelled);
        OrderWorkflow.AllowedFor(UserRole.SalesRep, true, false, OrderStatus.Draft)
            .Should().Equal(OrderStatus.Submitted, OrderStatus.Cancelled);
        OrderWorkflow.AllowedFor(UserRole.SalesRep, true, false, OrderStatus.Submitted).Should().Equal(OrderStatus.Cancelled);
        OrderWorkflow.AllowedFor(UserRole.Dealer, true, false, OrderStatus.Draft).Should().BeEmpty();
        OrderWorkflow.AllowedFor(UserRole.Dealer, false, false, OrderStatus.Submitted).Should().Equal(OrderStatus.Cancelled);
        OrderWorkflow.AllowedFor(UserRole.Dealer, true, false, OrderStatus.Approved).Should().BeEmpty();
        OrderWorkflow.AllowedFor(null, true, true, OrderStatus.Draft).Should().BeEmpty();
    }

    [Fact]
    public void Change_status_writes_history_and_sets_submitted_at()
    {
        var order = new Order { Id = 7, OrderNumber = "SP-2026-000007" };
        var now = new DateTime(2026, 12, 23, 10, 0, 0, DateTimeKind.Utc);

        var entry = order.ChangeStatus(OrderStatus.Submitted, changedByUserId: 3, now, "ilk gönderim", authorizedByUserId: 9);

        order.Status.Should().Be(OrderStatus.Submitted);
        order.SubmittedAt.Should().Be(now);
        order.StatusHistory.Should().ContainSingle().Which.Should().BeSameAs(entry);
        entry.Should().BeEquivalentTo(new
        {
            OrderId = 7,
            FromStatus = (OrderStatus?)OrderStatus.Draft,
            ToStatus = OrderStatus.Submitted,
            ChangedByUserId = 3,
            AuthorizedByUserId = (int?)9,
            ChangedAt = now,
            Note = "ilk gönderim",
        });
    }

    [Fact]
    public void Change_status_rejects_invalid_transition_without_side_effects()
    {
        var order = new Order { OrderNumber = "SP-2026-000008", Status = OrderStatus.Delivered };

        var act = () => order.ChangeStatus(OrderStatus.Cancelled, 1, DateTime.UtcNow, null);

        act.Should().Throw<InvalidOperationException>();
        order.Status.Should().Be(OrderStatus.Delivered);
        order.StatusHistory.Should().BeEmpty();
    }
}
