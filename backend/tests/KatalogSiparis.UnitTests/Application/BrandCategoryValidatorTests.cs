using FluentValidation;
using KatalogSiparis.Application.Catalog;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.UnitTests.Application;

public sealed class BrandCategoryValidatorTests
{
    private static readonly IServiceProvider Services =
        KatalogSiparis.Application.DependencyInjection.AddApplication(new ServiceCollection()).BuildServiceProvider();

    private static readonly byte[] Version = [1];

    private static IValidator<T> Validator<T>() => Services.GetRequiredService<IValidator<T>>();

    [Fact]
    public void Limit_values_are_valid()
    {
        var name = new string('a', 100);

        Validator<BrandInput>().Validate(new BrandInput(name)).IsValid.Should().BeTrue();
        Validator<BrandInput>().Validate(new BrandInput("A > B")).IsValid.Should().BeTrue();
        Validator<UpdateBrandInput>().Validate(new UpdateBrandInput(name, Version)).IsValid.Should().BeTrue();
        Validator<CategoryInput>().Validate(new CategoryInput(name, null)).IsValid.Should().BeTrue();
        Validator<UpdateCategoryInput>().Validate(new UpdateCategoryInput(name, 1, 10_000, Version))
            .IsValid.Should().BeTrue();
    }

    [Theory]
    [InlineData("")]
    [InlineData(null)]
    public void Empty_brand_name_is_rejected(string? name)
    {
        Validator<BrandInput>().Validate(new BrandInput(name!)).Errors
            .Should().ContainSingle().Which.PropertyName.Should().Be("Name");
        Validator<UpdateBrandInput>().Validate(new UpdateBrandInput(name!, Version)).Errors
            .Should().ContainSingle().Which.PropertyName.Should().Be("Name");
    }

    [Fact]
    public void Long_brand_name_and_missing_row_version_are_rejected()
    {
        Validator<BrandInput>().Validate(new BrandInput(new string('a', 101))).Errors
            .Should().ContainSingle().Which.PropertyName.Should().Be("Name");
        Validator<UpdateBrandInput>().Validate(new UpdateBrandInput("Marka", [])).Errors
            .Should().ContainSingle().Which.PropertyName.Should().Be("RowVersion");
        Validator<UpdateCategoryInput>().Validate(new UpdateCategoryInput("Kategori", null, 0, [])).Errors
            .Should().ContainSingle().Which.PropertyName.Should().Be("RowVersion");
    }

    [Theory]
    [InlineData("", 0, "Name")]
    [InlineData("Cilt > Güneş", 0, "Name")]
    [InlineData("Kategori", -1, "SortOrder")]
    [InlineData("Kategori", 10_001, "SortOrder")]
    public void Invalid_category_is_rejected(string name, int sortOrder, string field)
    {
        Validator<CategoryInput>().Validate(new CategoryInput(name, null, sortOrder)).Errors
            .Should().ContainSingle().Which.PropertyName.Should().Be(field);
        Validator<UpdateCategoryInput>().Validate(new UpdateCategoryInput(name, null, sortOrder, Version)).Errors
            .Should().ContainSingle().Which.PropertyName.Should().Be(field);
    }

    [Fact]
    public void Long_category_name_is_rejected() =>
        Validator<CategoryInput>().Validate(new CategoryInput(new string('a', 101), null)).Errors
            .Should().ContainSingle().Which.PropertyName.Should().Be("Name");
}
