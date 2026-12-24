using KatalogSiparis.Application.Catalog;

namespace KatalogSiparis.UnitTests.Application;

public class CatalogNamesTests
{
    [Theory]
    [InlineData("Kategori", "KATEGORİ")]
    [InlineData("Bioxcin", "BIOXCIN")]
    [InlineData("Işıltı", "IŞILTI")]
    [InlineData("  Cilt   Bakım ", "cilt bakım")]
    public void Same_name_in_different_case_has_same_key(string a, string b) =>
        CatalogNames.Key(a).Should().Be(CatalogNames.Key(b));

    [Theory]
    [InlineData("Şampuan", "Sampuan")]
    [InlineData("L'Oreal", "Loreal")]
    public void Different_names_have_different_keys(string a, string b) =>
        CatalogNames.Key(a).Should().NotBe(CatalogNames.Key(b));
}
