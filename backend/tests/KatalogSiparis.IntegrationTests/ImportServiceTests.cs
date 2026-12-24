using System.Globalization;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.DataImport;
using KatalogSiparis.Domain.Common;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>Aktarım işinin yaşam döngüsü: yarıda kesilme, tek aktarım kilidi, yarım kalmış kayıt. Uçlar ImportTests'te.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class ImportServiceTests(ApiFactory factory) : IAsyncLifetime
{
    private static readonly string[] Headers =
        ["Barkod", "Ürün Adı", "Marka", "Kategori", "Birim", "Koli İçi Adet", "KDV Oranı", "Fiyat"];

    private readonly string _tag = "AKT" + Guid.NewGuid().ToString("N")[..8];
    private readonly AsyncServiceScope _scope = factory.Services.CreateAsyncScope();
    private AppDbContext Db => _scope.ServiceProvider.GetRequiredService<AppDbContext>();
    private ImportService Service => _scope.ServiceProvider.GetRequiredService<ImportService>();

    public Task InitializeAsync() => Task.CompletedTask;

    public async Task DisposeAsync()
    {
        await Db.Products.IgnoreQueryFilters().Where(p => p.Name.StartsWith(_tag)).ExecuteDeleteAsync();
        await _scope.DisposeAsync();
    }

    [Fact]
    public async Task Cancelled_import_is_marked_failed_with_partial_counts()
    {
        // İstemci koptu: ilk ürün kaydedilince iptal edilir, kalan yüzlerce satır işlenmemeli.
        using var cancellation = new CancellationTokenSource();
        var upload = await UploadAsync(400);
        var cancelAfterFirst = CancelAfterFirstProductAsync(cancellation);

        var act = () => Service.ImportProductsAsync(upload, cancellation.Token);

        await act.Should().ThrowAsync<OperationCanceledException>();
        await cancelAfterFirst;
        var job = await LastJobAsync();
        job.Status.Should().Be(ImportJobStatus.Failed);
        job.TotalRows.Should().Be(400);
        job.SuccessRows.Should().BeInRange(1, 399);
        // Başlayan satır tamamlanır: ürün, denetim kaydı ve rapordaki sayı birbirini tutar.
        var ids = await Db.Products.Where(p => p.Name.StartsWith(_tag)).Select(p => p.Id).ToListAsync();
        ids.Should().HaveCount(job.SuccessRows);
        var entityIds = ids.ConvertAll(id => id.ToString(CultureInfo.InvariantCulture));
        (await Db.AuditLogs.CountAsync(a => a.Entity == nameof(Product) && a.Action == "Ürün eklendi" && entityIds.Contains(a.EntityId!)))
            .Should().Be(job.SuccessRows);
    }

    [Fact]
    public async Task Second_import_is_rejected_while_one_is_running()
    {
        using var cancellation = new CancellationTokenSource();
        var running = Service.ImportProductsAsync(await UploadAsync(400), cancellation.Token);
        await using var other = factory.Services.CreateAsyncScope();
        var second = other.ServiceProvider.GetRequiredService<ImportService>();
        var upload = await UploadAsync(1, other);

        var act = () => second.ImportProductsAsync(upload);

        (await act.Should().ThrowAsync<ConflictException>()).WithMessage(ImportService.BusyMessage);
        await cancellation.CancelAsync();
        await FluentActions.Awaiting(() => running).Should().ThrowAsync<OperationCanceledException>();
        // Kilit hatadan sonra da bırakılır.
        await second.ImportProductsAsync(upload);
    }

    [Fact]
    public async Task Job_left_running_by_a_crash_is_closed_by_the_next_import()
    {
        var abandoned = new ImportJob { FileName = "yarim.xlsx", Type = ImportJobType.Product, Status = ImportJobStatus.Processing };
        Db.ImportJobs.Add(abandoned);
        await Db.SaveChangesAsync();

        await Service.ImportProductsAsync(await UploadAsync(1));

        (await Db.ImportJobs.AsNoTracking().SingleAsync(j => j.Id == abandoned.Id)).Status.Should().Be(ImportJobStatus.Failed);
        (await LastJobAsync()).Status.Should().Be(ImportJobStatus.Completed);
    }

    private async Task CancelAfterFirstProductAsync(CancellationTokenSource cancellation)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        var deadline = DateTime.UtcNow.AddSeconds(30);
        while (DateTime.UtcNow < deadline && !await db.Products.AnyAsync(p => p.Name.StartsWith(_tag)))
        {
            await Task.Delay(1);
        }
        await cancellation.CancelAsync();
    }

    private Task<ImportJob> LastJobAsync() =>
        Db.ImportJobs.AsNoTracking().OrderByDescending(j => j.Id).FirstAsync();

    private async Task<ExcelUpload> UploadAsync(int count, AsyncServiceScope? scope = null)
    {
        // Çalışan aktarımın DbContext'i aynı anda kullanılamaz; o testte ayrı kapsam verilir.
        var services = (scope ?? _scope).ServiceProvider;
        var db = services.GetRequiredService<AppDbContext>();
        var brand = await db.Brands.Select(b => b.Name).FirstAsync();
        var category = await db.Categories.Select(c => c.Name).FirstAsync();
        var start = Random.Shared.NextInt64(0, 90_000_000_000);
        var rows = Enumerable.Range(0, count).Select(i => (IReadOnlyList<string>)
        [
            Ean13.WithCheckDigit("2" + (start + i).ToString("D11", CultureInfo.InvariantCulture)),
            $"{_tag} {i}", brand, category, "Adet", "12", "20", "89,90",
        ]).ToList();
        var bytes = services.GetRequiredService<IExcelWriter>().Write([new("Ürünler", Headers, rows)]);
        return new ExcelUpload(new MemoryStream(bytes), bytes.Length, "liste.xlsx", ExcelUpload.ExcelContentType);
    }
}
