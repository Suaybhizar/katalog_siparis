using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using ClosedXML.Excel;
using KatalogSiparis.Application.DataExport;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using KatalogSiparis.Infrastructure.Persistence.Seed;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>/api/v1/exports: yetki, kapsam, hücre türleri, geri yükleme ve KVKK denetim kaydı.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class ExportTests(ApiFactory factory)
{
    private const string Root = "/api/v1/exports";
    private const string ExcelContentType = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";

    private static readonly string[] AdminOnly = [$"{Root}/products.xlsx", $"{Root}/price-lists/1.xlsx", $"{Root}/customers.xlsx"];

    /// <summary>Ortak veritabanındaki diğer siparişlerle karışmasın diye uzak, rastgele bir gün.</summary>
    private readonly DateOnly _day = new DateOnly(2060, 1, 1).AddDays(Random.Shared.Next(0, 30000));

    private string Range => $"?from={_day:yyyy-MM-dd}&to={_day:yyyy-MM-dd}";

    private string[] Reports =>
    [
        $"{Root}/reports/order-summary.xlsx{Range}",
        $"{Root}/reports/customer-sales.xlsx{Range}",
        $"{Root}/reports/top-products.xlsx{Range}",
    ];

    private string Orders => $"{Root}/orders.xlsx{Range}";

    // ---------- Yetki ve doğrulama ----------

    [Fact]
    public async Task Anonymous_is_401_everywhere()
    {
        using var client = factory.CreateClient();
        foreach (var path in (string[])[.. AdminOnly, .. Reports, Orders])
        {
            (await client.GetAsync(path)).StatusCode.Should().Be(HttpStatusCode.Unauthorized, path);
        }
    }

    [Theory]
    [InlineData(UserRole.Admin, true, true)]
    [InlineData(UserRole.Staff, false, true)]
    [InlineData(UserRole.SalesRep, false, false)]
    [InlineData(UserRole.Dealer, false, false)]
    public async Task Roles_reach_only_their_files(UserRole role, bool adminFiles, bool reports)
    {
        using var client = await factory.CreateClientAsAsync(role);
        foreach (var path in AdminOnly)
        {
            (await client.GetAsync(path)).StatusCode.Should().Be(adminFiles ? HttpStatusCode.OK : HttpStatusCode.Forbidden, path);
        }
        foreach (var path in Reports)
        {
            (await client.GetAsync(path)).StatusCode.Should().Be(reports ? HttpStatusCode.OK : HttpStatusCode.Forbidden, path);
        }
        (await client.GetAsync(Orders)).StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Theory]
    [InlineData("orders.xlsx")]
    [InlineData("reports/order-summary.xlsx")]
    [InlineData("reports/customer-sales.xlsx")]
    [InlineData("reports/top-products.xlsx")]
    public async Task Invalid_range_is_400(string file)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        foreach (var query in new[] { "", "?from=2026-12-05&to=2026-12-04", "?from=2026-01-01&to=2027-01-02" })
        {
            (await admin.GetAsync($"{Root}/{file}{query}")).StatusCode.Should().Be(HttpStatusCode.BadRequest, query);
        }
    }

    [Fact]
    public async Task Unknown_price_list_is_404()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        (await admin.GetAsync($"{Root}/price-lists/999999.xlsx")).StatusCode.Should().Be(HttpStatusCode.NotFound);
    }

    // ---------- Ürün ve fiyat listesi ----------

    [Fact]
    public async Task Products_file_lists_every_product_and_can_be_imported_back()
    {
        var passiveId = await DbAsync(async db =>
        {
            var source = await db.Products.AsNoTracking().OrderBy(p => p.Id).FirstAsync();
            var product = new Product
            {
                Barcode = "2000000000008", Name = "Pasif, dışa aktarma", BrandId = source.BrandId, CategoryId = source.CategoryId,
                Unit = source.Unit, PackSize = 12, VatRate = 10, BasePrice = 1234.56m, IsActive = false,
            };
            db.Products.Add(product);
            await db.SaveChangesAsync();
            return product.Id;
        });
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var bytes = await DownloadAsync(admin, $"{Root}/products.xlsx");

        using (var book = Open(bytes))
        {
            var sheet = book.Worksheets.First();
            Headers(sheet).Should().Equal(
                "Barkod", "Ürün Adı", "Marka", "Kategori", "Birim", "Koli İçi Adet", "KDV Oranı", "Fiyat (KDV hariç)");
            var expected = await DbAsync(db => db.Products.Select(p => new { p.Barcode, p.BasePrice, p.VatRate }).ToListAsync());
            var rows = sheet.RowsUsed().Skip(1).ToDictionary(r => r.Cell(1).GetText());
            rows.Keys.Should().BeEquivalentTo(expected.Select(p => p.Barcode));
            foreach (var product in expected)
            {
                rows[product.Barcode].Cell(8).GetValue<decimal>().Should().Be(product.BasePrice);
                rows[product.Barcode].Cell(8).DataType.Should().Be(XLDataType.Number);
                rows[product.Barcode].Cell(7).GetValue<decimal>().Should().Be(product.VatRate);
            }
        }

        // Alt kategori yolu, birim, KDV ve fiyat hatasız geri okunur; pasif dahil hiçbir ürün değişmez.
        var before = await SnapshotAsync();
        var job = await ImportAsync(admin, "/api/v1/imports/products", bytes);
        // Diğer testler ortak veritabanına kontrol hanesi hatalı barkodlar bırakır; başka red nedeni olmamalı.
        job.GetProperty("rejected").EnumerateArray().SelectMany(r => r.GetProperty("errors").EnumerateArray())
            .Select(e => e.GetProperty("message").GetString()).Should().OnlyContain(m => m!.Contains("kontrol hanesi"));
        job.GetProperty("successRows").GetInt32().Should().BeGreaterThanOrEqualTo(SeedData.Products.Length);
        job.GetProperty("added").GetInt32().Should().Be(0);
        (await SnapshotAsync()).Should().Equal(before);
        await DbAsync(db => db.Products.Where(p => p.Id == passiveId).ExecuteDeleteAsync());

        Task<List<string>> SnapshotAsync() => DbAsync(db => db.Products.AsNoTracking().OrderBy(p => p.Id)
            .Select(p => $"{p.Id}|{p.Name}|{p.BrandId}|{p.CategoryId}|{p.Unit}|{p.PackSize}|{p.VatRate}|{p.BasePrice}|{p.IsActive}")
            .ToListAsync());
    }

    [Fact]
    public async Task Price_list_file_can_be_imported_back()
    {
        var (id, count) = await DbAsync(async db =>
        {
            var list = await db.PriceListItems.GroupBy(i => i.PriceListId)
                .Select(g => new { g.Key, Count = g.Count() }).OrderByDescending(g => g.Count).FirstAsync();
            return (list.Key, list.Count);
        });
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var bytes = await DownloadAsync(admin, $"{Root}/price-lists/{id}.xlsx");

        using (var book = Open(bytes))
        {
            var sheet = book.Worksheets.First();
            Headers(sheet).Should().Equal("Barkod", "Fiyat (KDV hariç)", "Ürün Adı", "Marka");
            sheet.RowsUsed().Count().Should().Be(count + 1);
            sheet.Cell(2, 2).DataType.Should().Be(XLDataType.Number);
        }

        var job = await ImportAsync(admin, "/api/v1/imports/prices", bytes, id);
        job.GetProperty("status").GetString().Should().Be("Completed", job.ToString());
    }

    // ---------- Siparişler ----------

    [Fact]
    public async Task Orders_file_has_only_visible_orders_with_real_numbers_and_local_time()
    {
        var dealers = await SeedOrderAsync(SeedData.DealerCustomerCode, 1234.50m, note: "=1+1");
        var others = await SeedOrderAsync(await CodeOutsideRepAndDealerAsync(), 10m);

        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        using var dealer = await factory.CreateClientAsAsync(UserRole.Dealer);
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);

        Numbers(await DownloadAsync(admin, Orders)).Should().BeEquivalentTo([dealers, others]);
        Numbers(await DownloadAsync(rep, Orders)).Should().NotContain(others);

        var bytes = await DownloadAsync(dealer, Orders);
        Numbers(bytes).Should().Equal(dealers);
        using var book = Open(bytes);
        var orders = book.Worksheet("Siparişler");
        orders.Cell(2, 2).GetDateTime().Should().Be(_day.ToDateTime(new TimeOnly(0, 30)));
        orders.Cell(2, 9).DataType.Should().Be(XLDataType.Number);
        orders.Cell(2, 9).GetValue<decimal>().Should().Be(1234.50m);
        orders.Cell(2, 10).HasFormula.Should().BeFalse();
        orders.Cell(2, 10).GetText().Should().Be("=1+1");
        var lines = book.Worksheet("Satırlar");
        lines.RowsUsed().Skip(1).Select(r => r.Cell(1).GetText()).Should().Equal(dealers);
        lines.Cell(2, 2).DataType.Should().Be(XLDataType.Text);
        lines.Cell(2, 4).GetValue<int>().Should().Be(3);
        lines.Cell(2, 8).GetValue<decimal>().Should().Be(1234.50m);
    }

    [Fact]
    public async Task Orders_file_filters_by_status()
    {
        var submitted = await SeedOrderAsync(SeedData.DealerCustomerCode, 1m);
        await SeedOrderAsync(SeedData.DealerCustomerCode, 2m, OrderStatus.Cancelled);
        using var staff = await factory.CreateClientAsAsync(UserRole.Staff);

        Numbers(await DownloadAsync(staff, $"{Orders}&status=Submitted")).Should().Equal(submitted);
    }

    // ---------- Raporlar ----------

    [Fact]
    public async Task Report_files_match_the_report_totals()
    {
        await SeedOrderAsync(SeedData.DealerCustomerCode, 100.10m);
        await SeedOrderAsync(await CodeOutsideRepAndDealerAsync(), 20.05m);
        await SeedOrderAsync(SeedData.DealerCustomerCode, 999m, OrderStatus.Cancelled);
        using var staff = await factory.CreateClientAsAsync(UserRole.Staff);

        using (var book = Open(await DownloadAsync(staff, Reports[0])))
        {
            LastRow(book.Worksheet("Günler")).Cell(3).GetValue<decimal>().Should().Be(120.15m);
            LastRow(book.Worksheet("Aylar")).Cell(2).GetValue<int>().Should().Be(2);
            book.Worksheet("Durumlar").RowsUsed().Last().Cell(3).GetValue<decimal>().Should().Be(999m);
        }
        using (var book = Open(await DownloadAsync(staff, Reports[1])))
        {
            var sheet = book.Worksheets.First();
            sheet.RowsUsed().Count().Should().Be(4, "başlık, iki müşteri ve toplam");
            LastRow(sheet).Cell(5).GetValue<decimal>().Should().Be(120.15m);
        }
        using (var book = Open(await DownloadAsync(staff, Reports[2])))
        {
            LastRow(book.Worksheets.First()).Cell(4).GetValue<int>().Should().Be(6);
            LastRow(book.Worksheets.First()).Cell(5).GetValue<decimal>().Should().Be(120.15m);
        }
    }

    // ---------- Müşteriler ----------

    [Fact]
    public async Task Customers_file_excludes_deleted_and_download_is_audited_without_values()
    {
        var deleted = await AddCustomerAsync(isDeleted: true);
        var active = await AddCustomerAsync(isDeleted: false);
        var before = await DbAsync(db => db.AuditLogs.Select(a => a.Id).DefaultIfEmpty().MaxAsync());
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        using var book = Open(await DownloadAsync(admin, $"{Root}/customers.xlsx"));

        var rows = book.Worksheets.First().RowsUsed().Skip(1).ToDictionary(r => r.Cell(1).GetText());
        rows.Should().NotContainKey(deleted.Code);
        rows[active.Code].Cell(3).GetText().Should().Be("0123456789", "baştaki sıfır kaybolmaz");
        var audit = await DbAsync(db => db.AuditLogs.AsNoTracking()
            .Where(a => a.Id > before && a.Action == ExportService.CustomersExportedAction).SingleAsync());
        audit.UserId.Should().NotBeNull();
        audit.NewValues.Should().Contain($"{rows.Count}").And.NotContain(active.Title);
        await DbAsync(db => db.Customers.IgnoreQueryFilters()
            .Where(c => c.Id == deleted.Id || c.Id == active.Id).ExecuteDeleteAsync());
    }

    // ---------- Yardımcılar ----------

    private static async Task<byte[]> DownloadAsync(HttpClient client, string path)
    {
        var response = await client.GetAsync(path);
        response.StatusCode.Should().Be(HttpStatusCode.OK, await response.Content.ReadAsStringAsync());
        response.Content.Headers.ContentType!.MediaType.Should().Be(ExcelContentType);
        response.Content.Headers.ContentDisposition!.FileName.Should().EndWith(".xlsx");
        return await response.Content.ReadAsByteArrayAsync();
    }

    private static async Task<JsonElement> ImportAsync(HttpClient client, string path, byte[] bytes, int? priceListId = null)
    {
        using var content = new ByteArrayContent(bytes);
        content.Headers.ContentType = new MediaTypeHeaderValue(ExcelContentType);
        using var form = new MultipartFormDataContent { { content, "file", "liste.xlsx" } };
        if (priceListId is { } id)
        {
            form.Add(new StringContent($"{id}"), "priceListId");
        }
        var response = await client.PostAsync(path, form);
        response.StatusCode.Should().Be(HttpStatusCode.OK, await response.Content.ReadAsStringAsync());
        return await response.Content.ReadFromJsonAsync<JsonElement>();
    }

    private static XLWorkbook Open(byte[] bytes) => new(new MemoryStream(bytes));

    private static IEnumerable<string> Headers(IXLWorksheet sheet) => sheet.Row(1).CellsUsed().Select(c => c.GetText());

    private static IXLRow LastRow(IXLWorksheet sheet)
    {
        var row = sheet.RowsUsed().Last();
        row.Cell(1).GetText().Should().Be("Toplam");
        return row;
    }

    private static List<string> Numbers(byte[] bytes)
    {
        using var book = Open(bytes);
        return [.. book.Worksheet("Siparişler").RowsUsed().Skip(1).Select(r => r.Cell(1).GetText())];
    }

    private Task<string> CodeOutsideRepAndDealerAsync() => DbAsync(db => db.Customers
        .Where(c => c.Code != SeedData.DealerCustomerCode && !SeedData.SalesRepCustomerCodes.Contains(c.Code))
        .OrderBy(c => c.Id).Select(c => c.Code).FirstAsync());

    private async Task<Customer> AddCustomerAsync(bool isDeleted) => await DbAsync(async db =>
    {
        var customer = new Customer
        {
            Code = "EXP" + Guid.NewGuid().ToString("N")[..8].ToUpperInvariant(),
            Title = "Dışa Aktarma Test",
            TaxNumber = "0123456789",
            IsActive = true,
            IsDeleted = isDeleted,
            DeletedAt = isDeleted ? DateTime.UtcNow : null,
        };
        db.Customers.Add(customer);
        await db.SaveChangesAsync();
        return customer;
    });

    private async Task<string> SeedOrderAsync(
        string customerCode, decimal total, OrderStatus status = OrderStatus.Submitted, string? note = null) =>
        await DbAsync(async db =>
        {
            var product = await db.Products.OrderBy(p => p.Id).FirstAsync();
            // Istanbul 00:30, UTC'de bir önceki gün.
            var createdAt = _day.ToDateTime(TimeOnly.MinValue, DateTimeKind.Utc).AddHours(-3).AddMinutes(30);
            var order = new Order
            {
                OrderNumber = "SP-E" + Guid.NewGuid().ToString("N")[..16],
                CustomerId = await db.Customers.Where(c => c.Code == customerCode).Select(c => c.Id).SingleAsync(),
                CreatedByUserId = await db.Users.Where(u => u.Role == UserRole.Admin).Select(u => u.Id).FirstAsync(),
                Status = status,
                SubmittedAt = createdAt,
                Note = note,
                SubtotalExVat = total,
                GrandTotal = total,
            };
            order.Items.Add(new OrderItem
            {
                ProductId = product.Id, Barcode = product.Barcode, ProductName = product.Name,
                Quantity = 3, UnitPriceExVat = total / 3, LineTotalExVat = total,
            });
            db.Orders.Add(order);
            await db.SaveChangesAsync();
            await db.Orders.Where(o => o.Id == order.Id).ExecuteUpdateAsync(s => s.SetProperty(o => o.CreatedAt, createdAt));
            return order.OrderNumber;
        });

    private async Task<T> DbAsync<T>(Func<AppDbContext, Task<T>> run)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await run(scope.ServiceProvider.GetRequiredService<AppDbContext>());
    }
}
