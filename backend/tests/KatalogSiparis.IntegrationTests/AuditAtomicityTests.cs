using System.Globalization;
using System.Net;
using System.Net.Http.Json;
using KatalogSiparis.Application.Customers;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>Denetim kaydı yazılamayan işlem yapılmamış olmalı (izsiz kayıt kalmaz).</summary>
[Collection(ApiTestGroup.Name)]
public sealed class AuditAtomicityTests(ApiFactory factory)
{
    [Theory]
    [InlineData("product")]
    [InlineData("customer")]
    [InlineData("user")]
    public async Task Record_is_not_created_when_its_audit_fails(string kind)
    {
        var tag = Guid.NewGuid().ToString("N")[..12];
        var barcode = Random.Shared.NextInt64(10_000_000_000, 99_999_999_999).ToString(CultureInfo.InvariantCulture);
        await using var failing = factory.WithWebHostBuilder(b => b.ConfigureTestServices(services =>
            services.ConfigureDbContext<AppDbContext>(o => o.AddInterceptors(new FailCreationAudit()))));
        using var admin = await failing.CreateClientAsAsync(factory, UserRole.Admin);

        var response = kind switch
        {
            "product" => await admin.PostAsJsonAsync("/api/v1/admin/products", await ProductAsync(barcode)),
            "customer" => await admin.PostAsJsonAsync("/api/v1/customers", new CustomerInput(tag, "Denetim Testi")),
            _ => await admin.PostAsJsonAsync("/api/v1/users",
                new { email = $"{tag}@test.local", password = "kestane-Bulut-47-nehir", fullName = "Denetim Testi", role = "Staff" }),
        };

        response.StatusCode.Should().Be(HttpStatusCode.InternalServerError, await response.Content.ReadAsStringAsync());
        await using var db = TestDatabase.Open(ApiFactory.ConnectionString);
        (await db.Products.AnyAsync(p => p.Barcode == barcode)).Should().BeFalse();
        (await db.Customers.AnyAsync(c => c.Code == tag)).Should().BeFalse();
        (await db.Users.AnyAsync(u => u.Email == $"{tag}@test.local")).Should().BeFalse();
    }

    private static async Task<object> ProductAsync(string barcode)
    {
        await using var db = TestDatabase.Open(ApiFactory.ConnectionString);
        return new
        {
            barcode, name = "Denetim Testi", unit = "Adet", packSize = 1, vatRate = 20, basePrice = "10.00", isActive = true,
            brandId = await db.Brands.Select(b => b.Id).FirstAsync(),
            categoryId = await db.Categories.Select(c => c.Id).FirstAsync(),
        };
    }

    private sealed class FailCreationAudit : SaveChangesInterceptor
    {
        public override ValueTask<InterceptionResult<int>> SavingChangesAsync(
            DbContextEventData eventData, InterceptionResult<int> result, CancellationToken cancellationToken = default) =>
            eventData.Context!.ChangeTracker.Entries<AuditLog>().Any(e => e.Entity.Action.EndsWith("eklendi", StringComparison.Ordinal))
                ? throw new InvalidOperationException("Test: denetim kaydı yazılamadı")
                : ValueTask.FromResult(result);
    }
}
