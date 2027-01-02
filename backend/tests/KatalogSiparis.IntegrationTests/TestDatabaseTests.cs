namespace KatalogSiparis.IntegrationTests;

public sealed class TestDatabaseTests
{
    /// <summary>Koruma bağlantıdan önce çalışır; var olmayan sunucu adı yanlışlıkla bir şey silinmesini de önler.</summary>
    [Theory]
    [InlineData("KatalogSiparis")]
    [InlineData("")]
    public async Task Database_without_test_in_its_name_is_never_dropped(string name)
    {
        var drop = () => TestDatabase.DropAsync($"Server=sunucu.invalid;Database={name};Trusted_Connection=True");

        await drop.Should().ThrowAsync<InvalidOperationException>().WithMessage("*test veritabanı değil*");
    }
}
