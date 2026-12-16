using KatalogSiparis.Domain.Common;
using KatalogSiparis.Infrastructure.Persistence.Seed;

namespace KatalogSiparis.UnitTests.Persistence;

public class SeedDataTests
{
    [Fact]
    public void Counts_match_CLAUDE_md()
    {
        SeedData.Brands.Should().HaveCount(3);
        SeedData.Categories.Should().HaveCount(5);
        SeedData.Products.Should().HaveCount(30);
        SeedData.Customers.Should().HaveCount(5);
    }

    [Fact]
    public void Barcodes_are_unique_and_valid_ean13()
    {
        var barcodes = SeedData.Products.Select(p => p.Barcode).ToList();

        barcodes.Should().OnlyHaveUniqueItems();
        barcodes.Should().AllSatisfy(b => Ean13.IsValid(b).Should().BeTrue(b));
    }

    [Fact]
    public void Barcodes_follow_sequential_pattern()
    {
        SeedData.Products[0].Barcode.Should().Be("8690000000012");
        SeedData.Products[1].Barcode.Should().Be("8690000000029");
    }

    [Fact]
    public void Every_product_references_existing_brand_and_category()
    {
        var categoryNames = SeedData.Categories.Select(c => c.Name).ToHashSet();

        SeedData.Products.Should().AllSatisfy(p =>
        {
            SeedData.Brands.Should().Contain(p.Brand);
            categoryNames.Should().Contain(p.Category);
            p.Price.Should().BePositive();
            p.PackSize.Should().BeGreaterThanOrEqualTo(1);
        });
    }

    [Fact]
    public void Category_parents_are_defined_before_children()
    {
        var seen = new HashSet<string>();
        foreach (var (name, parent, _) in SeedData.Categories)
        {
            if (parent is not null)
            {
                seen.Should().Contain(parent);
            }
            seen.Add(name);
        }
    }

    [Fact]
    public void Customer_price_entries_reference_existing_customers_and_products()
    {
        var codes = SeedData.Customers.Select(c => c.Code).ToHashSet();
        var productNos = SeedData.Products.Select(p => p.No).ToHashSet();

        SeedData.CustomerPrices.Should().AllSatisfy(cp =>
        {
            codes.Should().Contain(cp.Customer);
            productNos.Should().Contain(cp.ProductNo);
        });
    }

    [Fact]
    public void Users_have_one_per_role_and_reference_existing_customers()
    {
        SeedData.Users.Select(u => u.Role).Should().BeEquivalentTo(Enum.GetValues<KatalogSiparis.Domain.Enums.UserRole>());
        SeedData.Users.Select(u => u.Email).Should().OnlyHaveUniqueItems();

        var codes = SeedData.Customers.Select(c => c.Code).ToHashSet();
        codes.Should().Contain(SeedData.DealerCustomerCode);
        codes.Should().Contain(SeedData.SalesRepCustomerCodes);
    }

    [Theory]
    [InlineData("64.50", "58.05")]
    [InlineData("42.75", "38.48")] // 38,475 → yarım kuruş yukarı
    [InlineData("89.90", "80.91")]
    public void DealerPrice_rounds_half_away_from_zero(string basePrice, string expected) =>
        SeedData.DealerPrice(decimal.Parse(basePrice, System.Globalization.CultureInfo.InvariantCulture))
            .Should().Be(decimal.Parse(expected, System.Globalization.CultureInfo.InvariantCulture));
}
