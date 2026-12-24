using System.Globalization;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using ClosedXML.Excel;
using KatalogSiparis.Api.Uploads;
using KatalogSiparis.Application.DataImport;
using KatalogSiparis.Domain.Common;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>/api/v1/imports uçları. Marka ve kategori eklenmez; eklenen ürün, liste, kalem ve iş kayıtları silinir.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class ImportTests(ApiFactory factory) : IAsyncLifetime
{
    private const string Root = "/api/v1/imports";
    private const string PriceHeader = "Fiyat (KDV hariç)";

    private static readonly string[] ProductHeaders =
        ["Barkod", "Ürün Adı", "Marka", "Kategori", "Birim", "Koli İçi Adet", "KDV Oranı", PriceHeader];

    private static readonly string[] PriceHeaders = ["Barkod", PriceHeader];

    private readonly string _tag = "IMP" + Guid.NewGuid().ToString("N")[..8].ToUpperInvariant();
    private int _lastJobId;
    private string _brand = "";
    private string _category = "";
    private int _brandId;
    private int _categoryId;

    public async Task InitializeAsync()
    {
        await DbAsync(async db =>
        {
            _lastJobId = await db.ImportJobs.MaxAsync(j => (int?)j.Id) ?? 0;
            var brand = await db.Brands.OrderBy(b => b.Id).FirstAsync();
            var categories = await db.Categories.AsNoTracking().ToListAsync();
            var category = categories.OrderBy(c => c.Id).First(c => categories.All(o => o.ParentId != c.Id));
            var path = category.Name;
            for (var parent = category.ParentId; parent is not null;)
            {
                var node = categories.Single(c => c.Id == parent);
                path = $"{node.Name} > {path}";
                parent = node.ParentId;
            }
            (_brand, _brandId, _category, _categoryId) = (brand.Name, brand.Id, path, category.Id);
            return 0;
        });
    }

    public Task DisposeAsync() => DbAsync(async db =>
    {
        var tag = _tag;
        var lists = db.PriceLists.Where(l => l.Name.StartsWith(tag)).Select(l => l.Id);
        await db.PriceListItems.IgnoreQueryFilters().Where(i => lists.Contains(i.PriceListId)).ExecuteDeleteAsync();
        await db.PriceLists.Where(l => l.Name.StartsWith(tag)).ExecuteDeleteAsync();
        await db.Products.IgnoreQueryFilters().Where(p => p.Name.StartsWith(tag)).ExecuteDeleteAsync();
        return await db.ImportJobs.Where(j => j.Id > _lastJobId).ExecuteDeleteAsync();
    });

    // ---------- Yetki ----------

    [Fact]
    public async Task Anonymous_is_401_everywhere()
    {
        using var client = factory.CreateClient();

        foreach (var response in await CallAllAsync(client))
        {
            response.StatusCode.Should().Be(HttpStatusCode.Unauthorized, response.RequestMessage!.RequestUri!.ToString());
        }
        (await NewJobCountAsync()).Should().Be(0);
    }

    [Theory]
    [InlineData(UserRole.Staff)]
    [InlineData(UserRole.SalesRep)]
    [InlineData(UserRole.Dealer)]
    public async Task Other_roles_are_403_everywhere(UserRole role)
    {
        using var client = await factory.CreateClientAsAsync(role);

        foreach (var response in await CallAllAsync(client))
        {
            response.StatusCode.Should().Be(HttpStatusCode.Forbidden, response.RequestMessage!.RequestUri!.ToString());
        }
        (await NewJobCountAsync()).Should().Be(0);
    }

    // ---------- Ürün aktarımı ----------

    [Fact]
    public async Task Ten_row_file_imports_valid_rows_and_reports_invalid_ones()
    {
        var updated = await AddProductAsync("güncellenecek");
        var passive = await AddProductAsync("pasif", p => p.IsActive = false);
        var deleted = await AddProductAsync("silinmiş", p =>
        {
            p.IsDeleted = true;
            p.DeletedAt = DateTime.UtcNow;
        });
        var new1 = NewBarcode();
        var new2 = NewBarcode();
        var new3 = NewBarcode();
        var unknownBrand = NewBarcode();
        var ambiguous = NewBarcode();
        var wrongCheckDigit = NewBarcode();
        wrongCheckDigit = wrongCheckDigit[..12] + (char)('0' + (wrongCheckDigit[12] - '0' + 1) % 10);
        var missingBrand = $"{_tag} olmayan marka";
        var file = Workbook(ProductHeaders,
            Row(new1, "yeni 1", price: 89.9, vat: Percent(0.20)),
            Row(updated.Barcode, "güncel", price: "1.234,56", vat: 10),
            Row(passive.Barcode, "pasif güncel", price: 15.5),
            Row(deleted.Barcode, "geri geldi", price: "42,00"),
            Row(double.Parse(new2, CultureInfo.InvariantCulture), "yeni 2", price: 7),
            Row(new3, "yeni 3", price: "3,50"),
            Row(unknownBrand, "marka hatası", brand: missingBrand),
            Row(ambiguous, "fiyat hatası", price: "1.234"),
            Row(wrongCheckDigit, "barkod hatası"),
            Row(new1, "yinelenen"));
        using var admin = await AdminAsync();

        var job = await ReadAsync(await PostProductsAsync(admin, file), HttpStatusCode.OK);

        job.GetProperty("type").GetString().Should().Be("Product");
        job.GetProperty("status").GetString().Should().Be("CompletedWithErrors");
        job.GetProperty("fileName").GetString().Should().Be("liste.xlsx");
        job.GetProperty("createdAt").GetString().Should().EndWith("Z");
        Counts(job).Should().Be((10, 6, 4, 3, 2, 1));
        var rejected = job.GetProperty("rejected").EnumerateArray().ToList();
        rejected.Select(r => r.GetProperty("row").GetInt32()).Should().Equal(8, 9, 10, 11);
        var expected = new (string Column, string Message)[]
        {
            ("Marka", $"\"{missingBrand}\" adlı marka kayıtlı değil; önce markayı ekleyin veya yazımı düzeltin."),
            (PriceHeader, "\"1.234\" belirsiz: nokta binlik ayracıysa 1234 yazın; kuruş için virgül kullanın, ör. 89,90."),
            ("Barkod", "Barkodun kontrol hanesi hatalı; barkodu kontrol edin."),
            ("Barkod", ImportService.DuplicateBarcodeMessage(2)),
        };
        rejected.Select(r => r.GetProperty("errors").EnumerateArray()
                .Select(e => (e.GetProperty("column").GetString()!, e.GetProperty("message").GetString()!)).Single())
            .Should().Equal(expected);

        var products = await DbAsync(db => db.Products.AsNoTracking().Where(p => p.Name.StartsWith(_tag)).ToListAsync());
        products.Should().HaveCount(6);
        products.Select(p => p.Barcode).Should().NotContain([unknownBrand, ambiguous, wrongCheckDigit]);
        products.Should().OnlyContain(p => p.BrandId == _brandId && p.CategoryId == _categoryId && p.PackSize == 12 && p.Unit == "Adet");
        Product Of(string barcode) => products.Single(p => p.Barcode == barcode);
        (Of(new1).Name, Of(new1).BasePrice, Of(new1).VatRate, Of(new1).IsActive).Should().Be(($"{_tag} yeni 1", 89.9m, 20m, true));
        (Of(new2).BasePrice, Of(new3).BasePrice).Should().Be((7m, 3.5m));
        (Of(updated.Barcode).Id, Of(updated.Barcode).BasePrice, Of(updated.Barcode).VatRate, Of(updated.Barcode).IsActive)
            .Should().Be((updated.Id, 1234.56m, 10m, true));
        (Of(passive.Barcode).Id, Of(passive.Barcode).BasePrice, Of(passive.Barcode).IsActive).Should().Be((passive.Id, 15.5m, false));
        (Of(deleted.Barcode).Id, Of(deleted.Barcode).BasePrice, Of(deleted.Barcode).IsDeleted).Should().Be((deleted.Id, 42m, false));

        await ShouldBeAuditedAsync("Ürün eklendi", Of(new1).Id, Of(new2).Id, Of(new3).Id);
        await ShouldBeAuditedAsync("Ürün güncellendi", updated.Id, passive.Id);
        await ShouldBeAuditedAsync("Geri getirildi", deleted.Id);

        var id = job.GetProperty("id").GetInt32();
        using var errors = await DownloadAsync(admin, $"{Root}/{id}/errors.xlsx", $"aktarim-{id}-hatalar.xlsx");
        var sheet = errors.Worksheet(1);
        Texts(sheet.Row(1), 10).Should().Equal([.. ProductHeaders, "Hata", "Dosyadaki Satır"]);
        sheet.LastRowUsed()!.RowNumber().Should().Be(5);
        for (var i = 0; i < expected.Length; i++)
        {
            sheet.Cell(i + 2, 9).GetString().Should().Be($"{expected[i].Column}: {expected[i].Message}");
            sheet.Cell(i + 2, 10).GetString().Should().Be((i + 8).ToString(CultureInfo.InvariantCulture));
        }
    }

    [Fact]
    public async Task Corrected_error_file_can_be_uploaded_again()
    {
        var first = NewBarcode();
        var badBarcode = NewBarcode();
        var broken = badBarcode[..12] + (char)('0' + (badBarcode[12] - '0' + 1) % 10);
        var file = Workbook(ProductHeaders,
            Row(first, "tamam"),
            Row(NewBarcode(), "marka", brand: $"{_tag} yok"),
            Row(NewBarcode(), "fiyat", price: "1.234", vat: Percent(0.20)),
            Row(broken, "barkod", price: 12.5),
            Row(first, "yinelenen"));
        using var admin = await AdminAsync();
        var job = await ReadAsync(await PostProductsAsync(admin, file), HttpStatusCode.OK);
        var id = job.GetProperty("id").GetInt32();
        using var errors = await DownloadAsync(admin, $"{Root}/{id}/errors.xlsx", $"aktarim-{id}-hatalar.xlsx");
        var sheet = errors.Worksheet(1);
        sheet.Cell(2, 3).Value = _brand;
        sheet.Cell(3, 8).Value = "1234";
        sheet.Cell(4, 1).Value = badBarcode;
        sheet.Cell(5, 1).Value = NewBarcode();
        using var corrected = new MemoryStream();
        errors.SaveAs(corrected);

        var second = await ReadAsync(await PostProductsAsync(admin, corrected.ToArray()), HttpStatusCode.OK);

        second.GetProperty("status").GetString().Should().Be("Completed");
        Counts(second).Should().Be((4, 4, 0, 4, 0, 0));
        (await DbAsync(db => db.Products.CountAsync(p => p.Name.StartsWith(_tag)))).Should().Be(5);
        (await DbAsync(db => db.Products.Where(p => p.Name == _tag + " fiyat").Select(p => p.BasePrice).SingleAsync()))
            .Should().Be(1234m);
    }

    [Fact]
    public async Task Detail_returns_only_first_100_rejected_rows_but_file_has_all()
    {
        var file = Workbook(ProductHeaders,
            [.. Enumerable.Range(0, 105).Select(i => Row(NewBarcode(), $"satır {i}", brand: $"{_tag} yok"))]);
        using var admin = await AdminAsync();

        var job = await ReadAsync(await PostProductsAsync(admin, file), HttpStatusCode.OK);

        job.GetProperty("rejectedRows").GetInt32().Should().Be(105);
        job.GetProperty("rejected").GetArrayLength().Should().Be(100);
        var id = job.GetProperty("id").GetInt32();
        using var errors = await DownloadAsync(admin, $"{Root}/{id}/errors.xlsx", $"aktarim-{id}-hatalar.xlsx");
        errors.Worksheet(1).LastRowUsed()!.RowNumber().Should().Be(106);
    }

    // ---------- Fiyat aktarımı ----------

    [Fact]
    public async Task Price_import_adds_and_updates_without_touching_other_items()
    {
        var existing = await AddProductAsync("mevcut kalem");
        var added = await AddProductAsync("yeni kalem");
        var untouched = await AddProductAsync("dokunulmayan");
        var listId = await AddPriceListAsync((existing.Id, 10m), (untouched.Id, 33m));
        var unknown = NewBarcode();
        var file = Workbook(PriceHeaders, [existing.Barcode, "12,50"], [added.Barcode, 20.25], [unknown, 5]);
        using var admin = await AdminAsync();

        var job = await ReadAsync(await PostPricesAsync(admin, listId.ToString(CultureInfo.InvariantCulture), file), HttpStatusCode.OK);

        job.GetProperty("type").GetString().Should().Be("Price");
        job.GetProperty("status").GetString().Should().Be("CompletedWithErrors");
        job.GetProperty("priceListId").GetInt32().Should().Be(listId);
        job.GetProperty("priceListName").GetString().Should().StartWith(_tag);
        Counts(job).Should().Be((3, 2, 1, 1, 1, 0));
        var row = job.GetProperty("rejected")[0];
        row.GetProperty("row").GetInt32().Should().Be(4);
        row.GetProperty("errors")[0].GetProperty("column").GetString().Should().Be("Barkod");
        row.GetProperty("errors")[0].GetProperty("message").GetString().Should().Be(ImportService.UnknownBarcodeMessage);
        var items = await DbAsync(db => db.PriceListItems.AsNoTracking()
            .Where(i => i.PriceListId == listId)
            .ToDictionaryAsync(i => i.ProductId, i => i.Price));
        items.Should().BeEquivalentTo(new Dictionary<int, decimal>
        {
            [existing.Id] = 12.5m,
            [added.Id] = 20.25m,
            [untouched.Id] = 33m,
        });
    }

    [Fact]
    public async Task Unknown_price_list_is_404()
    {
        using var admin = await AdminAsync();

        var response = await PostPricesAsync(admin, int.MaxValue.ToString(CultureInfo.InvariantCulture),
            Workbook(PriceHeaders, [NewBarcode(), 5]));

        response.StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await NewJobCountAsync()).Should().Be(0);
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("0")]
    [InlineData("-1")]
    [InlineData("abc")]
    public async Task Missing_price_list_id_is_400(string? priceListId)
    {
        using var admin = await AdminAsync();

        var response = await PostPricesAsync(admin, priceListId, Workbook(PriceHeaders, [NewBarcode(), 5]));

        await ShouldBeFieldErrorAsync(response, "priceListId", "Fiyat listesi seçilmelidir.");
        (await NewJobCountAsync()).Should().Be(0);
    }

    // ---------- Dosya doğrulaması ----------

    public static TheoryData<string, string> InvalidFiles => new()
    {
        { "missing", ExcelUpload.RequiredMessage },
        { "csv", ExcelUpload.UnsupportedMessage },
        { "contentType", ExcelUpload.UnsupportedMessage },
        { "tooLarge", ExcelUpload.TooLargeMessage },
        { "overRequestLimit", ExcelUpload.TooLargeMessage },
        { "brokenZip", "Excel dosyası okunamadı; dosya bozuk veya şifreli olabilir." },
        { "missingColumn", $"Dosyada şu sütunlar eksik: {PriceHeader}. Şablonu indirip kullanın." },
        { "noRows", ImportService.NoRowsMessage },
    };

    [Theory]
    [MemberData(nameof(InvalidFiles))]
    public async Task Invalid_file_is_400_and_creates_no_job(string kind, string message)
    {
        var listId = (await AddPriceListAsync()).ToString(CultureInfo.InvariantCulture);
        using var admin = await AdminAsync();

        foreach (var prices in new[] { false, true })
        {
            var valid = prices
                ? Workbook(PriceHeaders, [NewBarcode(), 5])
                : Workbook(ProductHeaders, Row(NewBarcode(), "x"));
            var (bytes, fileName, contentType) = kind switch
            {
                "missing" => (null, "a.xlsx", ExcelUpload.ExcelContentType),
                "csv" => ("Barkod;Fiyat"u8.ToArray(), "a.csv", "text/csv"),
                "contentType" => (valid, "a.xlsx", "application/octet-stream"),
                "tooLarge" => (Zeros(ExcelUpload.MaxFileBytes + 1), "a.xlsx", ExcelUpload.ExcelContentType),
                "overRequestLimit" => (Zeros(ExcelUploadFormAttribute.MaxRequestBytes + 1), "a.xlsx", ExcelUpload.ExcelContentType),
                "brokenZip" => ([.. "PK\u0003\u0004"u8, .. "bozuk içerik"u8], "a.xlsx", ExcelUpload.ExcelContentType),
                "missingColumn" => (Workbook(prices ? ["Barkod"] : ProductHeaders[..^1], [NewBarcode()]), "a.xlsx", ExcelUpload.ExcelContentType),
                _ => (Workbook(prices ? PriceHeaders : ProductHeaders), "a.xlsx", (string?)ExcelUpload.ExcelContentType),
            };

            var response = prices
                ? await PostPricesAsync(admin, listId, bytes, fileName, contentType!)
                : await PostProductsAsync(admin, bytes, fileName, contentType!);

            await ShouldBeFieldErrorAsync(response, "file", message);
        }
        (await NewJobCountAsync()).Should().Be(0);
    }

    [Fact]
    public async Task Broken_form_is_400()
    {
        using var admin = await AdminAsync();
        using var broken = new ByteArrayContent("--x\r\nyarım"u8.ToArray());
        broken.Headers.ContentType = MediaTypeHeaderValue.Parse("multipart/form-data; boundary=x");

        var response = await admin.PostAsync($"{Root}/products", broken);

        await ShouldBeFieldErrorAsync(response, "file", ExcelUpload.RequiredMessage);
    }

    /// <summary>TestServer istek boyutu sınırını uygulamaz; RequestSizeLimit gerçek sunucuda (Kestrel) denenir.</summary>
    [Fact]
    public async Task Kestrel_request_limit_is_reported_as_400()
    {
        await using var kestrel = factory.WithWebHostBuilder(_ => { });
        kestrel.UseKestrel(0);
        using var admin = await kestrel.CreateClientAsAsync(factory, UserRole.Admin);
        admin.BaseAddress!.Port.Should().NotBe(80, "TestServer değil gerçek bağlantı noktası kullanılmalı");
        admin.DefaultRequestHeaders.ExpectContinue = true;

        var response = await PostProductsAsync(admin, Zeros(ExcelUploadFormAttribute.MaxRequestBytes + 1));

        await ShouldBeFieldErrorAsync(response, "file", ExcelUpload.TooLargeMessage);
        (await NewJobCountAsync()).Should().Be(0);
    }

    // ---------- Geçmiş ve şablonlar ----------

    [Fact]
    public async Task List_is_paged_newest_first()
    {
        using var admin = await AdminAsync();
        var older = await ReadAsync(await PostProductsAsync(admin,
            Workbook(ProductHeaders, Row(NewBarcode(), "eski", brand: $"{_tag} yok")), "eski.xlsx"), HttpStatusCode.OK);
        var newer = await ReadAsync(await PostProductsAsync(admin,
            Workbook(ProductHeaders, Row(NewBarcode(), "yeni")), "yeni.xlsx"), HttpStatusCode.OK);

        var first = await ReadAsync(await admin.GetAsync($"{Root}?pageSize=1"), HttpStatusCode.OK);
        var second = await ReadAsync(await admin.GetAsync($"{Root}?page=2&pageSize=1"), HttpStatusCode.OK);

        first.GetProperty("totalCount").GetInt32().Should().BeGreaterThanOrEqualTo(2);
        var newest = first.GetProperty("items").EnumerateArray().Should().ContainSingle().Which;
        newest.GetProperty("id").GetInt32().Should().Be(newer.GetProperty("id").GetInt32());
        newest.GetProperty("fileName").GetString().Should().Be("yeni.xlsx");
        newest.GetProperty("status").GetString().Should().Be("Completed");
        newest.GetProperty("rejectedRows").GetInt32().Should().Be(0);
        newest.GetProperty("createdAt").GetString().Should().EndWith("Z");
        var previous = second.GetProperty("items")[0];
        previous.GetProperty("id").GetInt32().Should().Be(older.GetProperty("id").GetInt32());
        previous.GetProperty("rejectedRows").GetInt32().Should().Be(1);
    }

    [Theory]
    [InlineData("pageSize=101", "pageSize")]
    [InlineData("pageSize=0", "pageSize")]
    [InlineData("page=0", "page")]
    public async Task Invalid_paging_is_400(string query, string field)
    {
        using var admin = await AdminAsync();

        var problem = await ReadAsync(await admin.GetAsync($"{Root}?{query}"), HttpStatusCode.BadRequest);

        problem.GetProperty("errors").TryGetProperty(field, out _).Should().BeTrue();
    }

    [Fact]
    public async Task Unknown_job_is_404()
    {
        using var admin = await AdminAsync();

        foreach (var path in new[] { $"{Root}/{int.MaxValue}", $"{Root}/{int.MaxValue}/errors.xlsx" })
        {
            var problem = await ReadAsync(await admin.GetAsync(path), HttpStatusCode.NotFound);
            problem.GetProperty("title").GetString().Should().Be("Aktarım bulunamadı.");
        }
    }

    [Fact]
    public async Task Job_without_rejected_rows_has_no_error_file()
    {
        using var admin = await AdminAsync();
        var job = await ReadAsync(
            await PostProductsAsync(admin, Workbook(ProductHeaders, Row(NewBarcode(), "temiz"))), HttpStatusCode.OK);
        var id = job.GetProperty("id").GetInt32();

        var detail = await ReadAsync(await admin.GetAsync($"{Root}/{id}"), HttpStatusCode.OK);
        var problem = await ReadAsync(await admin.GetAsync($"{Root}/{id}/errors.xlsx"), HttpStatusCode.NotFound);

        detail.GetProperty("added").GetInt32().Should().Be(1);
        problem.GetProperty("title").GetString().Should().Be("Bu aktarımda hatalı satır yok.");
    }

    [Theory]
    [InlineData("products", "urun-sablonu.xlsx")]
    [InlineData("prices", "fiyat-sablonu.xlsx")]
    public async Task Template_has_headers_and_no_data_rows(string type, string fileName)
    {
        using var admin = await AdminAsync();

        using var workbook = await DownloadAsync(admin, $"{Root}/templates/{type}", fileName);

        var headers = type == "products" ? ProductHeaders : PriceHeaders;
        var sheet = workbook.Worksheet(1);
        Texts(sheet.Row(1), headers.Length).Should().Equal(headers);
        sheet.Row(1).LastCellUsed()!.Address.ColumnNumber.Should().Be(headers.Length);
        sheet.LastRowUsed()!.RowNumber().Should().Be(1);
        if (type == "products")
        {
            workbook.Worksheet("Markalar").Column(1).CellsUsed().Select(c => c.GetString()).Should().Contain(_brand);
        }
    }

    [Fact]
    public async Task Unknown_template_is_404()
    {
        using var admin = await AdminAsync();

        (await admin.GetAsync($"{Root}/templates/orders")).StatusCode.Should().Be(HttpStatusCode.NotFound);
    }

    // ---------- Yardımcılar ----------

    private sealed record PercentValue(double Value);

    private static PercentValue Percent(double value) => new(value);

    private object[] Row(object barcode, string name, object? price = null, object? vat = null, string? brand = null) =>
        [barcode, $"{_tag} {name}", brand ?? _brand, _category, "Adet", 12, vat ?? 20, price ?? 10];

    /// <summary>Sayı, metin ve yüzde hücreleri gerçek türleriyle.</summary>
    private static byte[] Workbook(string[] headers, params object[][] rows)
    {
        using var workbook = new XLWorkbook();
        var sheet = workbook.AddWorksheet("Liste");
        for (var c = 0; c < headers.Length; c++)
        {
            sheet.Cell(1, c + 1).Value = headers[c];
        }
        for (var r = 0; r < rows.Length; r++)
        {
            for (var c = 0; c < rows[r].Length; c++)
            {
                var cell = sheet.Cell(r + 2, c + 1);
                switch (rows[r][c])
                {
                    case string text:
                        cell.Value = text;
                        break;
                    case PercentValue percent:
                        cell.Value = percent.Value;
                        cell.Style.NumberFormat.Format = "0%";
                        break;
                    default:
                        cell.Value = Convert.ToDouble(rows[r][c], CultureInfo.InvariantCulture);
                        break;
                }
            }
        }
        using var stream = new MemoryStream();
        workbook.SaveAs(stream);
        return stream.ToArray();
    }

    private static byte[] Zeros(long length)
    {
        var bytes = new byte[length];
        "PK\u0003\u0004"u8.CopyTo(bytes);
        return bytes;
    }

    private static string NewBarcode() => Ean13.WithCheckDigit(
        "28" + Random.Shared.NextInt64(1_000_000_000, 9_999_999_999).ToString(CultureInfo.InvariantCulture));

    private Task<HttpClient> AdminAsync() => factory.CreateClientAsAsync(UserRole.Admin);

    private static Task<HttpResponseMessage> PostProductsAsync(
        HttpClient client, byte[]? bytes, string fileName = "liste.xlsx", string contentType = ExcelUpload.ExcelContentType) =>
        PostAsync(client, $"{Root}/products", bytes, fileName, contentType, null);

    private static Task<HttpResponseMessage> PostPricesAsync(
        HttpClient client, string? priceListId, byte[]? bytes, string fileName = "fiyat.xlsx",
        string contentType = ExcelUpload.ExcelContentType) =>
        PostAsync(client, $"{Root}/prices", bytes, fileName, contentType, priceListId);

    private static async Task<HttpResponseMessage> PostAsync(
        HttpClient client, string path, byte[]? bytes, string fileName, string contentType, string? priceListId)
    {
        using var form = new MultipartFormDataContent();
        if (bytes is not null)
        {
            var file = new ByteArrayContent(bytes);
            file.Headers.ContentType = new MediaTypeHeaderValue(contentType);
            form.Add(file, "file", fileName);
        }
        if (priceListId is not null)
        {
            form.Add(new StringContent(priceListId), "priceListId");
        }
        // Boş multipart gönderilemez; dosyasız istekte alakasız bir alan bulunur.
        form.Add(new StringContent("x"), "baska");
        return await client.PostAsync(path, form);
    }

    private async Task<List<HttpResponseMessage>> CallAllAsync(HttpClient client) =>
    [
        await PostProductsAsync(client, Workbook(ProductHeaders, Row(NewBarcode(), "yetkisiz"))),
        await PostPricesAsync(client, "1", Workbook(PriceHeaders, [NewBarcode(), 5])),
        await client.GetAsync(Root),
        await client.GetAsync($"{Root}/1"),
        await client.GetAsync($"{Root}/1/errors.xlsx"),
        await client.GetAsync($"{Root}/templates/products"),
        await client.GetAsync($"{Root}/templates/prices"),
    ];

    private static async Task<JsonElement> ReadAsync(HttpResponseMessage response, HttpStatusCode expected)
    {
        response.StatusCode.Should().Be(expected, await response.Content.ReadAsStringAsync());
        return await response.Content.ReadFromJsonAsync<JsonElement>();
    }

    private static async Task ShouldBeFieldErrorAsync(HttpResponseMessage response, string field, string message)
    {
        var errors = (await ReadAsync(response, HttpStatusCode.BadRequest)).GetProperty("errors");
        errors.EnumerateObject().Should().ContainSingle().Which.Name.Should().Be(field);
        errors.GetProperty(field).EnumerateArray().Select(e => e.GetString()).Should().Equal(message);
    }

    private static async Task<XLWorkbook> DownloadAsync(HttpClient client, string path, string fileName)
    {
        var response = await client.GetAsync(path);
        response.StatusCode.Should().Be(HttpStatusCode.OK, await response.Content.ReadAsStringAsync());
        response.Content.Headers.ContentType!.MediaType.Should().Be(ExcelUpload.ExcelContentType);
        response.Content.Headers.ContentDisposition!.FileName!.Trim('"').Should().Be(fileName);
        return new XLWorkbook(new MemoryStream(await response.Content.ReadAsByteArrayAsync()));
    }

    private static List<string> Texts(IXLRow row, int count) =>
        [.. Enumerable.Range(1, count).Select(c => row.Cell(c).GetString())];

    /// <summary>(toplam, başarılı, reddedilen, eklenen, güncellenen, geri getirilen)</summary>
    private static (int, int, int, int, int, int) Counts(JsonElement job)
    {
        int Get(string name) => job.GetProperty(name).GetInt32();
        return (Get("totalRows"), Get("successRows"), Get("rejectedRows"), Get("added"), Get("updated"), Get("restored"));
    }

    private async Task<T> DbAsync<T>(Func<AppDbContext, Task<T>> query)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await query(scope.ServiceProvider.GetRequiredService<AppDbContext>());
    }

    private Task<int> NewJobCountAsync() => DbAsync(db => db.ImportJobs.CountAsync(j => j.Id > _lastJobId));

    private Task<Product> AddProductAsync(string name, Action<Product>? configure = null) => DbAsync(async db =>
    {
        var product = new Product
        {
            Barcode = NewBarcode(),
            Name = $"{_tag} {name}",
            Unit = "Adet",
            BrandId = _brandId,
            CategoryId = _categoryId,
            PackSize = 12,
            VatRate = 20m,
            BasePrice = 1m,
        };
        configure?.Invoke(product);
        db.Products.Add(product);
        await db.SaveChangesAsync();
        return product;
    });

    private Task<int> AddPriceListAsync(params (int ProductId, decimal Price)[] items) => DbAsync(async db =>
    {
        var list = new PriceList { Name = $"{_tag} {Guid.NewGuid():N}" };
        db.PriceLists.Add(list);
        await db.SaveChangesAsync();
        db.PriceListItems.AddRange(items.Select(i =>
            new PriceListItem { PriceListId = list.Id, ProductId = i.ProductId, Price = i.Price }));
        await db.SaveChangesAsync();
        return list.Id;
    });

    private Task<int> ShouldBeAuditedAsync(string action, params int[] productIds) => DbAsync(async db =>
    {
        foreach (var productId in productIds)
        {
            var entityId = productId.ToString(CultureInfo.InvariantCulture);
            (await db.AuditLogs.CountAsync(a =>
                    a.Entity == nameof(Product) && a.EntityId == entityId && a.Action == action && a.UserId != null))
                .Should().Be(1, $"{action}: {productId}");
        }
        return 0;
    });
}
