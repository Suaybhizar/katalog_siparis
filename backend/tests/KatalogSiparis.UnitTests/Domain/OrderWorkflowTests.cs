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
    [InlineData(UserRole.Admin)]
    [InlineData(UserRole.Staff)]
    public void Admin_and_staff_can_make_every_valid_transition_on_any_order(UserRole role)
    {
        foreach (var (from, to) in Valid)
        {
            OrderWorkflow.IsAllowed(role, createdByUser: false, from, to).Should().BeTrue($"{from} → {to}");
        }
    }

    [Fact]
    public void Sales_rep_can_only_submit_or_cancel_own_draft()
    {
        foreach (var (from, to) in Valid)
        {
            var expected = from == OrderStatus.Draft;
            OrderWorkflow.IsAllowed(UserRole.SalesRep, createdByUser: true, from, to).Should().Be(expected, $"{from} → {to}");
            OrderWorkflow.IsAllowed(UserRole.SalesRep, createdByUser: false, from, to).Should().BeFalse($"başkasının {from} → {to}");
        }
    }

    [Fact]
    public void Dealer_can_only_cancel_a_submitted_order()
    {
        foreach (var from in All)
        {
            foreach (var to in All)
            {
                var expected = (from, to) == (OrderStatus.Submitted, OrderStatus.Cancelled);
                // Siparişi firma da girmiş olabilir; sonuç değişmez (D-044).
                OrderWorkflow.IsAllowed(UserRole.Dealer, createdByUser: true, from, to).Should().Be(expected, $"{from} → {to}");
                OrderWorkflow.IsAllowed(UserRole.Dealer, createdByUser: false, from, to).Should().Be(expected, $"{from} → {to}");
            }
        }
    }

    [Fact]
    public void No_role_can_make_an_invalid_transition()
    {
        foreach (var role in Enum.GetValues<UserRole>())
        {
            OrderWorkflow.IsAllowed(role, true, OrderStatus.Delivered, OrderStatus.Cancelled).Should().BeFalse();
            OrderWorkflow.IsAllowed(role, true, OrderStatus.Draft, OrderStatus.Approved).Should().BeFalse();
        }
    }

    [Fact]
    public void Allowed_for_lists_buttons_per_role()
    {
        OrderWorkflow.AllowedFor(UserRole.Staff, false, OrderStatus.Submitted)
            .Should().Equal(OrderStatus.Approved, OrderStatus.Cancelled);
        OrderWorkflow.AllowedFor(UserRole.SalesRep, true, OrderStatus.Draft)
            .Should().Equal(OrderStatus.Submitted, OrderStatus.Cancelled);
        OrderWorkflow.AllowedFor(UserRole.SalesRep, true, OrderStatus.Submitted).Should().BeEmpty();
        OrderWorkflow.AllowedFor(UserRole.Dealer, true, OrderStatus.Draft).Should().BeEmpty();
        OrderWorkflow.AllowedFor(UserRole.Dealer, false, OrderStatus.Submitted).Should().Equal(OrderStatus.Cancelled);
        OrderWorkflow.AllowedFor(UserRole.Dealer, true, OrderStatus.Approved).Should().BeEmpty();
        OrderWorkflow.AllowedFor(null, true, OrderStatus.Draft).Should().BeEmpty();
    }

    [Fact]
    public void Change_status_writes_history_and_sets_submitted_at()
    {
        var order = new Order { Id = 7, OrderNumber = "SP-2026-000007" };
        var now = new DateTime(2026, 12, 23, 10, 0, 0, DateTimeKind.Utc);

        var entry = order.ChangeStatus(OrderStatus.Submitted, changedByUserId: 3, now, "ilk gönderim");

        order.Status.Should().Be(OrderStatus.Submitted);
        order.SubmittedAt.Should().Be(now);
        order.StatusHistory.Should().ContainSingle().Which.Should().BeSameAs(entry);
        entry.Should().BeEquivalentTo(new
        {
            OrderId = 7,
            FromStatus = (OrderStatus?)OrderStatus.Draft,
            ToStatus = OrderStatus.Submitted,
            ChangedByUserId = 3,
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
