using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.IntegrationTests;

/// <summary>
/// Ortak test veritabanına dokunmaması gereken testler için ayrı veritabanları.
/// Ad, ortak test veritabanının adına ek getirilerek üretilir; CI bağlantı dizesiyle de çalışır.
/// </summary>
internal static class TestDatabase
{
    public static string ConnectionStringFor(string suffix)
    {
        var builder = new SqlConnectionStringBuilder(ApiFactory.ConnectionString);
        builder.InitialCatalog += "_" + suffix;
        return builder.ConnectionString;
    }

    public static AppDbContext Open(string connectionString) =>
        new(new DbContextOptionsBuilder<AppDbContext>().UseSqlServer(connectionString).Options);

    /// <summary>Testler geliştirme veritabanıyla aynı sunucudadır; adı test veritabanı olmayan hiçbir şey silinmez.</summary>
    public static async Task DropAsync(string connectionString)
    {
        var name = new SqlConnectionStringBuilder(connectionString).InitialCatalog;
        if (!name.Contains("_Test", StringComparison.Ordinal))
        {
            throw new InvalidOperationException($"\"{name}\" bir test veritabanı değil, silinmedi. Adında \"_Test\" olmalı (KATALOG_TEST_CONNECTION).");
        }

        await using var db = Open(connectionString);
        await db.Database.EnsureDeletedAsync();
    }
}
