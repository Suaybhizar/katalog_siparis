using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Enums;
using Microsoft.AspNetCore.Hosting;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>Açılıştaki migration ve seed davranışı. Her test kendi veritabanını kullanır.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class SeedingTests(ApiFactory factory)
{
    [Fact]
    public async Task Production_runs_migrations_but_not_seed()
    {
        var connectionString = TestDatabase.ConnectionStringFor("Prod");
        await TestDatabase.DropAsync(connectionString);
        try
        {
            // Bayrak açık ve seed şifreleri tanımlı (ApiFactory); yine de üretimde seed çalışmamalı.
            await using (var production = factory.WithWebHostBuilder(b =>
            {
                b.UseEnvironment("Production");
                b.UseSetting("ConnectionStrings:Default", connectionString);
                b.UseSetting("Database:MigrateAndSeedOnStartup", "true");
            }))
            {
                _ = production.Server;
            }

            await using var db = TestDatabase.Open(connectionString);
            (await db.Database.GetPendingMigrationsAsync()).Should().BeEmpty();
            (await db.Database.GetAppliedMigrationsAsync()).Should().NotBeEmpty();
            (await db.Brands.CountAsync()).Should().Be(0);
            (await db.Products.IgnoreQueryFilters().CountAsync()).Should().Be(0);
            (await db.Users.CountAsync()).Should().Be(0);
        }
        finally
        {
            await TestDatabase.DropAsync(connectionString);
        }
    }

    [Fact]
    public async Task Users_are_created_when_catalog_exists_but_users_are_missing()
    {
        var connectionString = TestDatabase.ConnectionStringFor("Users");
        await TestDatabase.DropAsync(connectionString);
        try
        {
            // 1) Şifreler henüz user-secrets'ta yok: katalog yüklenir, kullanıcı oluşmaz.
            await StartDevelopmentAsync(connectionString, adminPassword: "", userPassword: "");
            await using (var db = TestDatabase.Open(connectionString))
            {
                (await db.Products.CountAsync()).Should().Be(30);
                (await db.Users.CountAsync()).Should().Be(0);
            }

            // 2) Şifreler sonradan tanımlandı: ürün verisi olsa da eksik kullanıcılar eklenir.
            var adminPassword = "Adm!" + Guid.NewGuid().ToString("N");
            var userPassword = "Usr!" + Guid.NewGuid().ToString("N");
            await StartDevelopmentAsync(connectionString, adminPassword, userPassword);
            await using (var db = TestDatabase.Open(connectionString))
            {
                var users = await db.Users.ToListAsync();
                users.Select(u => u.Role).Should().BeEquivalentTo(
                    [UserRole.Admin, UserRole.Staff, UserRole.SalesRep, UserRole.Dealer]);

                var dealerCustomerId = await db.Customers.Where(c => c.Code == "C001").Select(c => c.Id).SingleAsync();
                users.Single(u => u.Role == UserRole.Dealer).CustomerId.Should().Be(dealerCustomerId);

                var salesRep = users.Single(u => u.Role == UserRole.SalesRep);
                (await db.Customers.CountAsync(c => c.SalesRepUserId == salesRep.Id)).Should().Be(3);

                var hasher = factory.Services.GetRequiredService<IPasswordHasher>();
                hasher.Verify(users.Single(u => u.Role == UserRole.Admin).PasswordHash, adminPassword).Should().Be(PasswordVerification.Success);
                hasher.Verify(users.Single(u => u.Role == UserRole.Staff).PasswordHash, userPassword).Should().Be(PasswordVerification.Success);

                (await db.Products.CountAsync()).Should().Be(30);
            }

            // 3) Tekrar açılış: kullanıcılar çoğalmaz.
            await StartDevelopmentAsync(connectionString, adminPassword, userPassword);
            await using (var db = TestDatabase.Open(connectionString))
            {
                (await db.Users.CountAsync()).Should().Be(4);
            }
        }
        finally
        {
            await TestDatabase.DropAsync(connectionString);
        }
    }

    private async Task StartDevelopmentAsync(string connectionString, string adminPassword, string userPassword)
    {
        await using var host = factory.WithWebHostBuilder(b =>
        {
            b.UseEnvironment("Development");
            b.UseSetting("ConnectionStrings:Default", connectionString);
            b.UseSetting("Database:MigrateAndSeedOnStartup", "true");
            b.UseSetting("Seed:AdminPassword", adminPassword);
            b.UseSetting("Seed:DefaultUserPassword", userPassword);
        });
        _ = host.Server;
    }
}
