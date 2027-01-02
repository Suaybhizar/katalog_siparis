using System.Data.Common;
using System.Globalization;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using KatalogSiparis.Api.Images;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Products;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.DependencyInjection;
using SkiaSharp;

namespace KatalogSiparis.IntegrationTests;

/// <summary>PUT /products/{barcode}/image (D-041). Her test kendi ürününü ekler; seed ürünlerinin görsellerine dokunmaz.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class ProductImageTests(ApiFactory factory)
{
    private const int MaxFileBytes = 2_097_152;

    private static readonly byte[] JpegHeader = [0xFF, 0xD8, 0xFF, 0xE0];
    private static readonly byte[] PngHeader = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    private static readonly byte[] WebPHeader = [.. "RIFF"u8, 9, 0, 0, 0, .. "WEBP"u8];

    // ---------- Ana akış ----------

    [Theory]
    [InlineData("foto.jpg", "image/jpeg", ".jpg")]
    [InlineData("foto.JPEG", "image/jpeg", ".jpg")]
    [InlineData("foto.png", "image/png", ".png")]
    [InlineData("foto.webp", "image/webp", ".webp")]
    public async Task Admin_uploads_image_and_it_is_served_anonymously(string clientName, string contentType, string extension)
    {
        var barcode = await AddProductAsync();
        var bytes = Image(contentType);
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var url = await UploadOkAsync(admin, barcode, bytes, clientName, contentType);

        url.Should().Contain($"/images/products/{barcode}{extension}?v=").And.StartWith("http");
        using var anonymous = factory.CreateClient();
        var image = await anonymous.GetAsync(url);
        image.StatusCode.Should().Be(HttpStatusCode.OK);
        image.Content.Headers.ContentType!.MediaType.Should().Be(contentType);
        (await image.Content.ReadAsByteArrayAsync()).Should().Equal(bytes);

        // Aynı adres katalog detayında ve listesinde.
        var detail = await admin.GetFromJsonAsync<JsonElement>($"/api/v1/products/{barcode}");
        detail.GetProperty("imageUrl").GetString().Should().Be(url);
        var list = await admin.GetFromJsonAsync<JsonElement>($"/api/v1/products?barcodes={barcode}");
        list.GetProperty("items")[0].GetProperty("imageUrl").GetString().Should().Be(url);
    }

    [Fact]
    public async Task Published_image_has_no_embedded_metadata()
    {
        var barcode = await AddProductAsync();
        var png = RealPng(20, 10);
        byte[] original = [.. png[..33], 0, 0, 0, 3, .. "eXIf"u8, 7, 7, 7, 0, 0, 0, 0, .. png[33..]];
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var url = await UploadOkAsync(admin, barcode, original, "a.png", "image/png");

        (await admin.GetByteArrayAsync(url)).Should().Equal(png);
    }

    [Fact]
    public async Task Other_format_replaces_old_file()
    {
        var barcode = await AddProductAsync();
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        await UploadOkAsync(admin, barcode, Image("image/jpeg"), "a.jpg", "image/jpeg");

        var url = await UploadOkAsync(admin, barcode, Image("image/png"), "b.png", "image/png");

        FilesOf(barcode).Should().Equal(barcode + ".png");
        var detail = await admin.GetFromJsonAsync<JsonElement>($"/api/v1/products/{barcode}");
        detail.GetProperty("imageUrl").GetString().Should().Be(url).And.Contain(".png?v=");
    }

    [Fact]
    public async Task Same_format_replaces_content_and_changes_version()
    {
        var barcode = await AddProductAsync();
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var second = Image("image/jpeg");

        var firstUrl = await UploadOkAsync(admin, barcode, Image("image/jpeg"), "a.jpg", "image/jpeg");
        var secondUrl = await UploadOkAsync(admin, barcode, second, "a.jpg", "image/jpeg");

        secondUrl.Should().NotBe(firstUrl);
        secondUrl.Split('?')[0].Should().Be(firstUrl.Split('?')[0]);
        (await admin.GetByteArrayAsync(secondUrl)).Should().Equal(second);
    }

    [Fact]
    public async Task Publishing_within_the_same_clock_tick_still_changes_version()
    {
        // Dosya saati adım adım ilerler; art arda iki yükleme aynı değişme zamanını alabilir.
        await using var scope = factory.Services.CreateAsyncScope();
        var store = scope.ServiceProvider.GetRequiredService<IProductImageStore>();
        var fileName = "tick-" + Guid.NewGuid().ToString("N") + ".jpg";
        await store.PublishAsync(await store.SaveTemporaryAsync(new MemoryStream([1])), fileName);
        var first = File.GetLastWriteTimeUtc(PathOf(fileName));

        var temporaryName = await store.SaveTemporaryAsync(new MemoryStream([2]));
        File.SetLastWriteTimeUtc(PathOf(temporaryName), first);
        await store.PublishAsync(temporaryName, fileName);

        File.GetLastWriteTimeUtc(PathOf(fileName)).Should().BeAfter(first);
        (await File.ReadAllBytesAsync(PathOf(fileName))).Should().Equal([2]);
    }

    [Fact]
    public async Task Real_image_gets_a_thumbnail_served_from_detail_and_lists()
    {
        var barcode = await AddProductAsync();
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var response = await UploadAsync(admin, barcode, RealPng(800, 400), "a.png", "image/png");

        var url = (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("thumbnailUrl").GetString();
        url.Should().Contain($"/images/products/thumbs/{barcode}.webp?v=");
        using var anonymous = factory.CreateClient();
        var thumbnail = await anonymous.GetAsync(url);
        thumbnail.StatusCode.Should().Be(HttpStatusCode.OK);
        thumbnail.Content.Headers.ContentType!.MediaType.Should().Be("image/webp");
        using var bitmap = SKBitmap.Decode(await thumbnail.Content.ReadAsByteArrayAsync());
        (bitmap.Width, bitmap.Height).Should().Be((320, 160));

        (await admin.GetFromJsonAsync<JsonElement>($"/api/v1/products/{barcode}"))
            .GetProperty("thumbnailUrl").GetString().Should().Be(url);
        (await admin.GetFromJsonAsync<JsonElement>($"/api/v1/admin/products?search={barcode}"))
            .GetProperty("items")[0].GetProperty("thumbnailUrl").GetString().Should().Be(url);
    }

    [Fact]
    public async Task Undecodable_image_is_accepted_without_thumbnail_and_removes_the_old_one()
    {
        var barcode = await AddProductAsync();
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        (await UploadAsync(admin, barcode, RealPng(400, 400), "a.png", "image/png")).StatusCode.Should().Be(HttpStatusCode.OK);
        File.Exists(PathOf(Path.Combine("thumbs", barcode + ".webp"))).Should().BeTrue();

        // İmzası doğru, içeriği rastgele.
        var response = await UploadAsync(admin, barcode, Image("image/jpeg"), "b.jpg", "image/jpeg");

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("thumbnailUrl").ValueKind.Should().Be(JsonValueKind.Null);
        File.Exists(PathOf(Path.Combine("thumbs", barcode + ".webp"))).Should().BeFalse();
    }

    [Fact]
    public async Task Thumbnail_of_an_older_image_is_not_offered()
    {
        var barcode = await AddProductAsync();
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        await UploadAsync(admin, barcode, RealPng(400, 400), "a.png", "image/png");

        // Büyük görsel değişti, küçük kopya yazılamadı.
        File.SetLastWriteTimeUtc(PathOf(barcode + ".png"), DateTime.UtcNow.AddMinutes(1));

        (await admin.GetFromJsonAsync<JsonElement>($"/api/v1/products/{barcode}"))
            .GetProperty("thumbnailUrl").ValueKind.Should().Be(JsonValueKind.Null);
    }

    [Fact]
    public async Task Successful_upload_writes_one_audit_log()
    {
        var barcode = await AddProductAsync();
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        await UploadOkAsync(admin, barcode, Image("image/png"), "gizli-ad.png", "image/png");

        var log = (await AuditLogsAsync(barcode)).Should().ContainSingle().Which;
        log.UserId.Should().NotBeNull();
        log.OldValues.Should().Contain($"{barcode}.jpg");
        log.NewValues.Should().Contain($"{barcode}.png").And.NotContain("gizli-ad");
    }

    [Fact]
    public async Task Inactive_product_accepts_image()
    {
        var barcode = await AddProductAsync(p => p.IsActive = false);
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        await UploadOkAsync(admin, barcode, Image("image/jpeg"), "a.jpg", "image/jpeg");
    }

    [Fact]
    public async Task Exact_size_limit_is_accepted()
    {
        var barcode = await AddProductAsync();
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        await UploadOkAsync(admin, barcode, Image("image/jpeg", MaxFileBytes), "a.jpg", "image/jpeg");

        new FileInfo(PathOf(barcode + ".jpg")).Length.Should().Be(MaxFileBytes);
    }

    // ---------- Yetki ve bulunamadı ----------

    [Fact]
    public async Task Anonymous_is_401()
    {
        using var client = factory.CreateClient();

        var response = await UploadAsync(client, await AddProductAsync(), Image("image/jpeg"), "a.jpg", "image/jpeg");

        response.StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Theory]
    [InlineData(UserRole.Staff)]
    [InlineData(UserRole.SalesRep)]
    [InlineData(UserRole.Dealer)]
    public async Task Other_roles_are_403(UserRole role)
    {
        var barcode = await AddProductAsync();
        using var client = await factory.CreateClientAsAsync(role);

        var response = await UploadAsync(client, barcode, Image("image/jpeg"), "a.jpg", "image/jpeg");

        response.StatusCode.Should().Be(HttpStatusCode.Forbidden);
        FilesOf(barcode).Should().BeEmpty();
    }

    [Fact]
    public async Task Unknown_or_deleted_product_is_404()
    {
        var deleted = await AddProductAsync(p => p.IsDeleted = true);
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        foreach (var barcode in new[] { NewBarcode(), deleted })
        {
            var response = await UploadAsync(admin, barcode, Image("image/jpeg"), "a.jpg", "image/jpeg");

            response.StatusCode.Should().Be(HttpStatusCode.NotFound);
            FilesOf(barcode).Should().BeEmpty();
        }
    }

    [Fact]
    public async Task Non_numeric_barcode_never_becomes_a_file_name()
    {
        var barcode = "X-" + NewBarcode();
        await AddProductAsync(p => p.Barcode = barcode);
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var response = await UploadAsync(admin, barcode, Image("image/jpeg"), "a.jpg", "image/jpeg");

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        FilesOf(barcode).Should().BeEmpty();
    }

    // ---------- Doğrulama ----------

    public static TheoryData<string, string, string, string> InvalidFiles => new()
    {
        { "empty", "a.jpg", "image/jpeg", ProductImageService.RequiredMessage },
        { "tooLarge", "a.jpg", "image/jpeg", ProductImageService.TooLargeMessage },
        { "overRequestLimit", "a.jpg", "image/jpeg", ProductImageService.TooLargeMessage },
        { "gif", "a.gif", "image/gif", ProductImageService.UnsupportedMessage },
        { "text", "a.jpg", "image/jpeg", ProductImageService.UnsupportedMessage },
        { "jpeg", "a.jpg", "image/png", ProductImageService.UnsupportedMessage },
        { "jpeg", "a.png", "image/jpeg", ProductImageService.UnsupportedMessage },
    };

    [Theory]
    [MemberData(nameof(InvalidFiles))]
    public async Task Invalid_file_is_400_and_old_image_stays(string kind, string fileName, string contentType, string message)
    {
        var barcode = await AddProductAsync();
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var original = Image("image/jpeg");
        var url = await UploadOkAsync(admin, barcode, original, "a.jpg", "image/jpeg");
        byte[] bytes = kind switch
        {
            "empty" => [],
            "tooLarge" => Image("image/jpeg", MaxFileBytes + 1),
            "overRequestLimit" => Image("image/jpeg", ImageUploadFormAttribute.MaxRequestBytes + 1),
            "gif" => [.. "GIF89a"u8, 1, 0, 1, 0, 0, 0],
            "text" => "bu bir görsel değil"u8.ToArray(),
            _ => Image("image/jpeg"),
        };

        var response = await UploadAsync(admin, barcode, bytes, fileName, contentType);

        await ShouldBeFileErrorAsync(response, message);
        await ShouldBeUnchangedAsync(admin, barcode, original, url);
    }

    [Fact]
    public async Task Missing_file_or_broken_form_is_400()
    {
        var path = ImagePath(await AddProductAsync());
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        using var otherField = new MultipartFormDataContent { { new StringContent("x"), "baska" } };
        await ShouldBeFileErrorAsync(await admin.PutAsync(path, otherField), ProductImageService.RequiredMessage);

        using var broken = new ByteArrayContent("--x\r\nyarım"u8.ToArray());
        broken.Headers.ContentType = MediaTypeHeaderValue.Parse("multipart/form-data; boundary=x");
        await ShouldBeFileErrorAsync(await admin.PutAsync(path, broken), ProductImageService.RequiredMessage);
    }

    [Fact]
    public async Task Json_body_is_415_with_turkish_title()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var response = await admin.PutAsJsonAsync(ImagePath(await AddProductAsync()), new { file = "x" });

        response.StatusCode.Should().Be(HttpStatusCode.UnsupportedMediaType);
        (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("title").GetString()
            .Should().Be("İstek biçimi desteklenmiyor.");
    }

    /// <summary>TestServer istek boyutu sınırını uygulamaz; RequestSizeLimit gerçek sunucuda (Kestrel) denenir.</summary>
    [Fact]
    public async Task Kestrel_request_limit_is_reported_as_400()
    {
        var barcode = await AddProductAsync();
        await using var kestrel = factory.WithWebHostBuilder(_ => { });
        kestrel.UseKestrel(0);
        using var admin = await kestrel.CreateClientAsAsync(factory, UserRole.Admin);
        admin.BaseAddress!.Port.Should().NotBe(80, "TestServer değil gerçek bağlantı noktası kullanılmalı");
        // Sunucu gövdeyi okumadan reddettiği için istemci göndermeden önce yanıtı beklesin.
        admin.DefaultRequestHeaders.ExpectContinue = true;

        var response = await UploadAsync(
            admin, barcode, Image("image/jpeg", ImageUploadFormAttribute.MaxRequestBytes + 1), "a.jpg", "image/jpeg");

        await ShouldBeFileErrorAsync(response, ProductImageService.TooLargeMessage);
    }

    // ---------- Dosya ve veritabanı hataları ----------

    [Fact]
    public async Task Upload_waits_for_a_short_read_of_the_old_file()
    {
        var barcode = await AddProductAsync();
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        await UploadOkAsync(admin, barcode, Image("image/jpeg"), "a.jpg", "image/jpeg");
        var second = Image("image/jpeg");

        Task<string> upload;
        await using (File.Open(PathOf(barcode + ".jpg"), FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
        {
            upload = UploadOkAsync(admin, barcode, second, "a.jpg", "image/jpeg");
            await Task.Delay(150);
        }

        (await admin.GetByteArrayAsync(await upload)).Should().Equal(second);
    }

    [Fact]
    public async Task Failed_publish_rolls_back_database_and_keeps_old_image()
    {
        var barcode = await AddProductAsync();
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var original = Image("image/jpeg");
        var url = await UploadOkAsync(admin, barcode, original, "a.jpg", "image/jpeg");
        // Hedef adda klasör olması taşımayı her işletim sisteminde kalıcı olarak engeller.
        var blocker = Directory.CreateDirectory(PathOf(barcode + ".png"));

        var response = await UploadAsync(admin, barcode, Image("image/png"), "b.png", "image/png");
        blocker.Delete();

        response.StatusCode.Should().Be(HttpStatusCode.InternalServerError);
        await ShouldBeUnchangedAsync(admin, barcode, original, url);
    }

    [Fact]
    public async Task Transient_commit_error_is_retried_without_duplicate_audit()
    {
        var barcode = await AddProductAsync();
        var bytes = Image("image/png");
        var failure = new FailFirstCommit();
        var options = new DbContextOptionsBuilder<AppDbContext>()
            .UseSqlServer(ApiFactory.ConnectionString, sql => sql.EnableRetryOnFailure(3))
            .AddInterceptors(failure)
            .Options;
        await using (var db = new AppDbContext(options))
        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var services = scope.ServiceProvider;
            var service = new ProductImageService(
                db,
                services.GetRequiredService<IProductImageStore>(),
                services.GetRequiredService<IImageUrlBuilder>(),
                services.GetRequiredService<IThumbnailGenerator>(),
                services.GetRequiredService<ICurrentUser>());

            await service.UploadAsync(barcode, new(new MemoryStream(bytes), bytes.Length, ".png", "image/png"));
        }

        failure.Commits.Should().Be(2);
        (await AuditLogsAsync(barcode)).Should().ContainSingle().Which.OldValues.Should().Contain($"{barcode}.jpg");
        FilesOf(barcode).Should().Equal(barcode + ".png");
        (await File.ReadAllBytesAsync(PathOf(barcode + ".png"))).Should().Equal(bytes);
        TemporaryFiles().Should().BeEmpty();
    }

    [Fact]
    public async Task Concurrent_product_change_is_409_and_old_image_stays()
    {
        var barcode = await AddProductAsync();
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var original = Image("image/jpeg");
        var url = await UploadOkAsync(admin, barcode, original, "a.jpg", "image/jpeg");
        await using var racing = factory.WithWebHostBuilder(b => b.ConfigureServices(services =>
            services.ConfigureDbContext<AppDbContext>(o => o.AddInterceptors(new ChangeProductBeforeSave(barcode)))));
        using var racingAdmin = await racing.CreateClientAsAsync(factory, UserRole.Admin);

        var response = await UploadAsync(racingAdmin, barcode, Image("image/png"), "b.png", "image/png");

        response.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("title").GetString()
            .Should().Be("Kayıt başka bir işlemle değişti, lütfen tekrar deneyin.");
        await ShouldBeUnchangedAsync(admin, barcode, original, url);
    }

    // ---------- Yardımcılar ----------

    private static string ImagePath(string barcode) => $"/api/v1/products/{barcode}/image";

    private string PathOf(string fileName) => Path.Combine(factory.ImagesRoot, fileName);

    private static byte[] RealPng(int width, int height)
    {
        using var bitmap = new SKBitmap(width, height);
        bitmap.Erase(SKColors.Teal);
        using var data = bitmap.Encode(SKEncodedImageFormat.Png, 100);
        return data.ToArray();
    }

    private string[] FilesOf(string barcode) =>
        [.. Directory.EnumerateFiles(factory.ImagesRoot, barcode + ".*").Select(f => Path.GetFileName(f))];

    private string[] TemporaryFiles() => Directory.GetFiles(factory.ImagesRoot, "*.tmp");

    /// <summary>Geçerli imza + rastgele içerik; her çağrıda farklı.</summary>
    private static byte[] Image(string contentType, int length = 256)
    {
        var bytes = new byte[length];
        Random.Shared.NextBytes(bytes);
        var header = contentType switch { "image/png" => PngHeader, "image/webp" => WebPHeader, _ => JpegHeader };
        header.CopyTo(bytes, 0);
        return bytes;
    }

    private static async Task<HttpResponseMessage> UploadAsync(
        HttpClient client, string barcode, byte[] bytes, string fileName, string contentType)
    {
        using var file = new ByteArrayContent(bytes);
        file.Headers.ContentType = new MediaTypeHeaderValue(contentType);
        using var form = new MultipartFormDataContent { { file, "file", fileName } };
        return await client.PutAsync(ImagePath(barcode), form);
    }

    private static async Task<string> UploadOkAsync(
        HttpClient client, string barcode, byte[] bytes, string fileName, string contentType)
    {
        var response = await UploadAsync(client, barcode, bytes, fileName, contentType);
        response.StatusCode.Should().Be(HttpStatusCode.OK, await response.Content.ReadAsStringAsync());
        return (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("imageUrl").GetString()!;
    }

    private static async Task ShouldBeFileErrorAsync(HttpResponseMessage response, string message)
    {
        response.StatusCode.Should().Be(HttpStatusCode.BadRequest, await response.Content.ReadAsStringAsync());
        response.Content.Headers.ContentType!.MediaType.Should().Be("application/problem+json");
        var errors = (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("errors");
        errors.EnumerateObject().Should().ContainSingle().Which.Name.Should().Be("file");
        errors.GetProperty("file").EnumerateArray().Select(e => e.GetString()).Should().Equal(message);
    }

    /// <summary>Tek başarılı yüklemeden sonraki durum aynen duruyor: dosya, veritabanı, denetim kaydı, geçici dosya yok.</summary>
    private async Task ShouldBeUnchangedAsync(HttpClient client, string barcode, byte[] original, string url)
    {
        FilesOf(barcode).Should().Equal(barcode + ".jpg");
        (await File.ReadAllBytesAsync(PathOf(barcode + ".jpg"))).Should().Equal(original);
        TemporaryFiles().Should().BeEmpty();
        var detail = await client.GetFromJsonAsync<JsonElement>($"/api/v1/products/{barcode}");
        detail.GetProperty("imageUrl").GetString().Should().Be(url);
        (await AuditLogsAsync(barcode)).Should().ContainSingle();
    }

    private static string NewBarcode() =>
        "8696" + Random.Shared.NextInt64(100_000_000, 999_999_999).ToString(CultureInfo.InvariantCulture);

    private async Task<string> AddProductAsync(Action<Product>? configure = null)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var template = await db.Products.AsNoTracking().FirstAsync();
        var barcode = NewBarcode();
        var product = new Product
        {
            Barcode = barcode,
            Name = "Görsel Testi",
            Unit = "Adet",
            BrandId = template.BrandId,
            CategoryId = template.CategoryId,
            BasePrice = 10m,
            VatRate = 20m,
            ImageFileName = barcode + ".jpg",
        };
        configure?.Invoke(product);
        db.Products.Add(product);
        await db.SaveChangesAsync();
        return product.Barcode;
    }

    private async Task<List<AuditLog>> AuditLogsAsync(string barcode)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var id = await db.Products.Where(p => p.Barcode == barcode).Select(p => p.Id).SingleAsync();
        var entityId = id.ToString(CultureInfo.InvariantCulture);
        return await db.AuditLogs.AsNoTracking()
            .Where(a => a.Entity == nameof(Product) && a.EntityId == entityId && a.Action == ProductImageService.UploadedAction)
            .ToListAsync();
    }

    private sealed class FailFirstCommit : DbTransactionInterceptor
    {
        public int Commits { get; private set; }

        public override ValueTask<InterceptionResult> TransactionCommittingAsync(
            DbTransaction transaction, TransactionEventData eventData, InterceptionResult result, CancellationToken cancellationToken = default) =>
            ++Commits == 1 ? throw new TimeoutException("Test: geçici hata") : ValueTask.FromResult(result);
    }

    /// <summary>Yükleme ürünü okuduktan sonra, kaydetmeden önce aynı ürünü başka bağlantıdan değiştirir.</summary>
    private sealed class ChangeProductBeforeSave(string barcode) : SaveChangesInterceptor
    {
        public override async ValueTask<InterceptionResult<int>> SavingChangesAsync(
            DbContextEventData eventData, InterceptionResult<int> result, CancellationToken cancellationToken = default)
        {
            if (eventData.Context!.ChangeTracker.Entries<Product>().Any())
            {
                await using var other = TestDatabase.Open(ApiFactory.ConnectionString);
                await other.Products.Where(p => p.Barcode == barcode)
                    .ExecuteUpdateAsync(s => s.SetProperty(p => p.PackSize, 99), cancellationToken);
            }
            return result;
        }
    }
}
