using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Metadata;

namespace KatalogSiparis.UnitTests.Persistence;

/// <summary>EF modelinin sütun sınırları. Veritabanına bağlanmaz.</summary>
public sealed class ModelConfigurationTests
{
    private static AppDbContext CreateContext() =>
        new(new DbContextOptionsBuilder<AppDbContext>().UseSqlServer("Server=unused").Options);

    [Fact]
    public void Order_item_discount_columns_have_money_and_percent_precision()
    {
        using var db = CreateContext();
        var entity = db.Model.FindEntityType(typeof(OrderItem))!;

        var rate = entity.FindProperty(nameof(OrderItem.DiscountRate))!;
        rate.GetPrecision().Should().Be(5);
        rate.GetScale().Should().Be(2);

        var amount = entity.FindProperty(nameof(OrderItem.LineDiscount))!;
        amount.GetPrecision().Should().Be(18);
        amount.GetScale().Should().Be(2);

        // Kontrol kısıtları çalışma zamanı modelinde tutulmaz; tasarım zamanı modelinden okunur.
        db.GetService<IDesignTimeModel>().Model.FindEntityType(typeof(OrderItem))!
            .GetCheckConstraints().Select(c => c.Name)
            .Should().Contain(["CK_OrderItems_DiscountRate", "CK_OrderItems_LineDiscount"]);
    }

    [Fact]
    public void Order_status_columns_accept_only_known_statuses()
    {
        using var db = CreateContext();
        var model = db.GetService<IDesignTimeModel>().Model;

        var orderCheck = model.FindEntityType(typeof(Order))!.GetCheckConstraints().Single(c => c.Name == "CK_Orders_Status");
        foreach (var name in Enum.GetNames<KatalogSiparis.Domain.Enums.OrderStatus>())
        {
            orderCheck.Sql.Should().Contain($"N'{name}'");
        }
        model.FindEntityType(typeof(OrderStatusHistory))!.GetCheckConstraints().Select(c => c.Name)
            .Should().Contain(["CK_OrderStatusHistory_ToStatus", "CK_OrderStatusHistory_FromStatus"]);
    }

    [Fact]
    public void Order_status_permission_is_consistent_and_limited_to_staff_and_sales_rep()
    {
        using var db = CreateContext();
        var user = db.GetService<IDesignTimeModel>().Model.FindEntityType(typeof(User))!;

        user.GetCheckConstraints().Select(c => c.Name)
            .Should().Contain(["CK_Users_OrderStatusGrant", "CK_Users_OrderStatusGrantRole"]);
        user.FindProperty(nameof(User.CanChangeOrderStatus)).Should().BeNull("hesaplanır, sütun değildir");
    }

    [Fact]
    public void Only_one_price_list_can_be_default()
    {
        using var db = CreateContext();
        var index = db.Model.FindEntityType(typeof(PriceList))!.GetIndexes()
            .Single(i => i.Properties.Single().Name == nameof(PriceList.IsDefault));

        index.IsUnique.Should().BeTrue();
        index.GetFilter().Should().Be("[IsDefault] = 1");
    }

    [Fact]
    public void Root_category_names_are_unique()
    {
        using var db = CreateContext();
        var index = db.Model.FindEntityType(typeof(Category))!.GetIndexes()
            .Single(i => i.Properties.Count == 1 && i.Properties[0].Name == nameof(Category.Name));

        index.IsUnique.Should().BeTrue();
        index.GetFilter().Should().Be("[ParentId] IS NULL");
    }

    [Fact]
    public void User_full_name_is_limited_to_200_characters_like_the_validator()
    {
        using var db = CreateContext();

        var property = db.Model.FindEntityType(typeof(User))!.FindProperty(nameof(User.FullName))!;

        property.GetMaxLength().Should().Be(200);
        property.IsNullable.Should().BeFalse();
    }
}
