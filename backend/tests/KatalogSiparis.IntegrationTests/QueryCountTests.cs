using System.Data.Common;
using System.Net;
using System.Text.Json;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>N+1 koruması: listede kayıt sayısı artınca veritabanına giden komut sayısı artmaz.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class QueryCountTests(ApiFactory factory)
{
    [Fact]
    public async Task Lists_use_the_same_number_of_queries_for_1_and_20_rows()
    {
        await SeedOrdersAsync(20, linesPerOrder: 3);
        var counter = new CommandCounter();
        await using var app = factory.WithWebHostBuilder(b => b.ConfigureTestServices(services =>
            services.ConfigureDbContext<AppDbContext>(o => o.AddInterceptors(counter))));
        using var client = await app.CreateClientAsAsync(factory, UserRole.Admin);
        var priceListId = await DbAsync(db => db.PriceListItems.GroupBy(i => i.PriceListId)
            .OrderByDescending(g => g.Count()).Select(g => g.Key).FirstAsync());

        foreach (var path in new[]
        {
            "/api/v1/products", "/api/v1/admin/products", "/api/v1/orders", $"/api/v1/price-lists/{priceListId}/items",
        })
        {
            var (one, oneRows) = await CountAsync(client, counter, $"{path}?pageSize=1");
            var (many, manyRows) = await CountAsync(client, counter, $"{path}?pageSize=20");

            oneRows.Should().Be(1, path);
            manyRows.Should().Be(20, path);
            one.Should().BeGreaterThan(0, "sayaç bağlı olmalı");
            many.Should().Be(one, path);
        }
    }

    [Fact]
    public async Task Order_detail_uses_the_same_number_of_queries_for_1_and_15_lines()
    {
        var small = (await SeedOrdersAsync(1, linesPerOrder: 1))[0];
        var large = (await SeedOrdersAsync(1, linesPerOrder: 15))[0];
        var counter = new CommandCounter();
        await using var app = factory.WithWebHostBuilder(b => b.ConfigureTestServices(services =>
            services.ConfigureDbContext<AppDbContext>(o => o.AddInterceptors(counter))));
        using var client = await app.CreateClientAsAsync(factory, UserRole.Admin);

        var (one, _) = await CountAsync(client, counter, $"/api/v1/orders/{small}");
        var (many, _) = await CountAsync(client, counter, $"/api/v1/orders/{large}");

        one.Should().BeGreaterThan(0);
        many.Should().Be(one);
    }

    private static async Task<(int Commands, int Rows)> CountAsync(HttpClient client, CommandCounter counter, string path)
    {
        counter.Reset();
        var response = await client.GetAsync(path);
        response.StatusCode.Should().Be(HttpStatusCode.OK, path);
        using var json = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
        return (counter.Count, json.RootElement.TryGetProperty("items", out var items) ? items.GetArrayLength() : 0);
    }

    private Task<List<int>> SeedOrdersAsync(int count, int linesPerOrder) => DbAsync(async db =>
    {
        var userId = await db.Users.Where(u => u.Role == UserRole.Admin).Select(u => u.Id).FirstAsync();
        var customerId = await db.Customers.OrderBy(c => c.Id).Select(c => c.Id).FirstAsync();
        var products = await db.Products.AsNoTracking().OrderBy(p => p.Id).Take(linesPerOrder).ToListAsync();
        var orders = Enumerable.Range(0, count).Select(_ => new Order
        {
            OrderNumber = "SP-Q" + Guid.NewGuid().ToString("N")[..16],
            CustomerId = customerId,
            CreatedByUserId = userId,
            Status = OrderStatus.Submitted,
            SubmittedAt = DateTime.UtcNow,
        }).ToList();
        foreach (var order in orders)
        {
            foreach (var product in products)
            {
                order.Items.Add(new OrderItem
                {
                    ProductId = product.Id, Barcode = product.Barcode, ProductName = product.Name, Quantity = 1,
                });
            }
        }
        db.Orders.AddRange(orders);
        await db.SaveChangesAsync();
        return orders.Select(o => o.Id).ToList();
    });

    private async Task<T> DbAsync<T>(Func<AppDbContext, Task<T>> run)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await run(scope.ServiceProvider.GetRequiredService<AppDbContext>());
    }

    private sealed class CommandCounter : DbCommandInterceptor
    {
        private int _count;

        public int Count => Volatile.Read(ref _count);

        public void Reset() => Volatile.Write(ref _count, 0);

        public override ValueTask<InterceptionResult<DbDataReader>> ReaderExecutingAsync(
            DbCommand command, CommandEventData eventData, InterceptionResult<DbDataReader> result, CancellationToken cancellationToken = default)
        {
            Interlocked.Increment(ref _count);
            return base.ReaderExecutingAsync(command, eventData, result, cancellationToken);
        }
    }
}
