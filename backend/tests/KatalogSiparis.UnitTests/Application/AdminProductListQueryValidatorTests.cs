using FluentValidation;
using KatalogSiparis.Application.Products;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.UnitTests.Application;

public sealed class AdminProductListQueryValidatorTests
{
    private static readonly IValidator<AdminProductListQuery> Validator =
        KatalogSiparis.Application.DependencyInjection.AddApplication(new ServiceCollection())
            .BuildServiceProvider().GetRequiredService<IValidator<AdminProductListQuery>>();

    [Fact]
    public void Default_and_limit_values_are_valid()
    {
        Validator.Validate(new AdminProductListQuery()).IsValid.Should().BeTrue();
        Validator.Validate(new AdminProductListQuery
        {
            PageSize = 100, Search = new string('a', 100), BrandId = 1, CategoryId = 1, IsActive = false,
        }).IsValid.Should().BeTrue();
    }

    [Theory]
    [InlineData(0, 20, null, null, null, "Page")]
    [InlineData(1, 0, null, null, null, "PageSize")]
    [InlineData(1, 101, null, null, null, "PageSize")]
    [InlineData(1, 20, 101, null, null, "Search")]
    [InlineData(1, 20, null, 0, null, "BrandId")]
    [InlineData(1, 20, null, null, -1, "CategoryId")]
    public void Out_of_range_values_are_rejected(
        int page, int pageSize, int? searchLength, int? brandId, int? categoryId, string field)
    {
        var result = Validator.Validate(new AdminProductListQuery
        {
            Page = page,
            PageSize = pageSize,
            Search = searchLength is { } length ? new string('a', length) : null,
            BrandId = brandId,
            CategoryId = categoryId,
        });

        result.Errors.Should().ContainSingle().Which.PropertyName.Should().Be(field);
    }
}
