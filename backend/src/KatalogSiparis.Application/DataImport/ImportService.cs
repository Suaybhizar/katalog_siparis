using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Pricing;
using KatalogSiparis.Application.Products;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.DataImport;

/// <summary>
/// Excel ile toplu aktarım (yetki API'de: yalnızca admin). Her satır ayrı kaydedilir: hatalı satır rapora yazılır,
/// diğerlerini durdurmaz. Ürün ve fiyat kuralları yönetim ekranınınkiyle aynı servislerden geçer.
/// </summary>
public sealed class ImportService(
    IAppDbContext db,
    IExcelReader reader,
    ProductAdminService products,
    PriceListService priceLists,
    IValidator<ProductInput> productValidator,
    IValidator<PriceListItemInput> priceValidator)
{
    public const int MaxRows = 5000;

    public const string BusyMessage = "Şu anda başka bir aktarım çalışıyor; bitmesini bekleyip tekrar deneyin.";
    public const string NoRowsMessage = "Dosyada aktarılacak satır yok.";
    public const string UnknownBarcodeMessage = "Bu barkodla kayıtlı bir ürün yok.";

    public static string DuplicateBarcodeMessage(int firstRow) => $"Bu barkod dosyada daha önce geçti (satır {firstRow}).";

    // Aynı anda tek aktarım. Süreç içi kilit: birden çok sunucu örneği çalışırsa dağıtık kilit gerekir.
    private static readonly SemaphoreSlim RunLock = new(1, 1);

    private enum Outcome
    {
        Added,
        Updated,
        Restored,
    }

    /// <summary>Ürün ekler veya günceller. Aktarım kaydının kimliğini döner.</summary>
    public async Task<int> ImportProductsAsync(ExcelUpload? upload, CancellationToken cancellationToken = default)
    {
        upload = await ExcelUpload.ValidateAsync(upload, cancellationToken);
        return await ExclusiveAsync(async () =>
        {
            var lookup = await CatalogLookup.LoadAsync(db, cancellationToken);
            return await RunAsync(ImportJobType.Product, upload, null,
                (row, errors) => ImportProductAsync(row, errors, lookup), cancellationToken);
        }, cancellationToken);
    }

    /// <summary>Seçilen fiyat listesine fiyat yazar. Listede yoksa ekler, varsa günceller; dosyada olmayanlara dokunmaz.</summary>
    public async Task<int> ImportPricesAsync(int priceListId, ExcelUpload? upload, CancellationToken cancellationToken = default)
    {
        upload = await ExcelUpload.ValidateAsync(upload, cancellationToken);
        return await ExclusiveAsync(async () =>
        {
            var list = await db.PriceLists.AsNoTracking().SingleOrDefaultAsync(p => p.Id == priceListId, cancellationToken)
                ?? throw new NotFoundException(PriceListService.NotFoundMessage);
            var productIds = await db.Products.AsNoTracking()
                .ToDictionaryAsync(p => p.Barcode, p => p.Id, cancellationToken);
            var prices = await db.PriceListItems.AsNoTracking()
                .Where(i => i.PriceListId == priceListId)
                .ToDictionaryAsync(i => i.ProductId, i => i.Price, cancellationToken);
            return await RunAsync(ImportJobType.Price, upload, list,
                (row, errors) => ImportPriceAsync(row, errors, priceListId, productIds, prices), cancellationToken);
        }, cancellationToken);
    }

    // ---------- Satırlar ----------

    /// <summary>Şablon sütunlarının sırasıyla hücreler.</summary>
    private sealed record Row(int Number, IReadOnlyList<ExcelCell> Cells);

    /// <summary>Satırın hataları; sütun başına yalnızca ilk hata tutulur.</summary>
    private sealed class RowErrors
    {
        public List<ImportError> Items { get; } = [];

        public T? Take<T>(ImportColumn column, Parsed<T> parsed)
        {
            if (parsed.Error is not null)
            {
                Add(column, parsed.Error);
            }
            return parsed.Value;
        }

        public void Add(ImportColumn? column, string message)
        {
            if (column is null || !Items.Exists(e => e.Column == column.Header))
            {
                Items.Add(new ImportError(column?.Header, message));
            }
        }

        public void Add(ValidationException exception)
        {
            foreach (var failure in exception.Errors)
            {
                Add(ImportColumns.OfProperty(failure.PropertyName), failure.ErrorMessage);
            }
        }
    }

    /// <summary>Kaydedildiyse sonucu, hata varsa null döner.</summary>
    private async Task<Outcome?> ImportProductAsync(
        Row row, RowErrors errors, CatalogLookup lookup)
    {
        var cells = row.Cells;
        var barcode = errors.Take(ImportColumns.Barcode, ImportCells.Barcode(cells[0]));
        var name = errors.Take(ImportColumns.Name, ImportCells.Text(cells[1]));
        var brand = errors.Take(ImportColumns.Brand, ImportCells.Text(cells[2]));
        var category = errors.Take(ImportColumns.Category, ImportCells.Text(cells[3]));
        var unit = errors.Take(ImportColumns.Unit, ImportCells.Text(cells[4]));
        var packSize = errors.Take(ImportColumns.PackSize, ImportCells.PackSize(cells[5]));
        var vatRate = errors.Take(ImportColumns.VatRate, ImportCells.VatRate(cells[6]));
        var price = errors.Take(ImportColumns.Price, ImportCells.Price(cells[7]));
        var brandId = brand is null ? 0 : errors.Take(ImportColumns.Brand, lookup.Brand(brand));
        var categoryId = category is null ? 0 : errors.Take(ImportColumns.Category, lookup.Category(category));

        // Kalan kurallar da şimdi denetlenir: kullanıcı satırdaki bütün hataları tek raporda görsün.
        var input = new ProductInput(barcode ?? "", name ?? "", brandId, categoryId, unit ?? "", packSize, vatRate, price);
        foreach (var failure in (await productValidator.ValidateAsync(input)).Errors)
        {
            errors.Add(ImportColumns.OfProperty(failure.PropertyName), failure.ErrorMessage);
        }
        if (errors.Items.Count > 0)
        {
            return null;
        }

        return await products.UpsertAsync(input) switch
        {
            ProductUpsertOutcome.Added => Outcome.Added,
            ProductUpsertOutcome.Restored => Outcome.Restored,
            _ => Outcome.Updated,
        };
    }

    private async Task<Outcome?> ImportPriceAsync(
        Row row, RowErrors errors, int priceListId, Dictionary<string, int> productIds, Dictionary<int, decimal> prices)
    {
        var barcode = errors.Take(ImportColumns.Barcode, ImportCells.Barcode(row.Cells[0]));
        var input = new PriceListItemInput(errors.Take(ImportColumns.Price, ImportCells.Price(row.Cells[1])));
        foreach (var failure in (await priceValidator.ValidateAsync(input)).Errors)
        {
            errors.Add(ImportColumns.OfProperty(failure.PropertyName), failure.ErrorMessage);
        }
        var productId = 0;
        if (barcode is not null && !productIds.TryGetValue(barcode, out productId))
        {
            errors.Add(ImportColumns.Barcode, UnknownBarcodeMessage);
        }
        if (errors.Items.Count > 0)
        {
            return null;
        }

        var exists = prices.TryGetValue(productId, out var current);
        if (!exists || current != input.Price)
        {
            await priceLists.UpsertItemAsync(priceListId, productId, input);
        }
        return exists ? Outcome.Updated : Outcome.Added;
    }

    // ---------- İş ----------

    private static async Task<int> ExclusiveAsync(Func<Task<int>> run, CancellationToken cancellationToken)
    {
        if (!await RunLock.WaitAsync(TimeSpan.Zero, cancellationToken))
        {
            throw new ConflictException(BusyMessage);
        }
        try
        {
            return await run();
        }
        finally
        {
            RunLock.Release();
        }
    }

    private async Task<int> RunAsync(
        ImportJobType type, ExcelUpload upload, PriceList? list, Func<Row, RowErrors, Task<Outcome?>> importRow,
        CancellationToken cancellationToken)
    {
        // Dosya düzeyindeki hatalar (bozuk dosya, eksik sütun) iş kaydı açılmadan 400 verir.
        var sheet = reader.Read(upload.Content, MaxRows);
        var positions = ImportColumns.Locate(ImportColumns.For(type), sheet.Headers);
        if (sheet.Rows.Count == 0)
        {
            throw ExcelUpload.Invalid(NoRowsMessage);
        }

        await CloseAbandonedJobsAsync(cancellationToken);
        var job = new ImportJob
        {
            FileName = ExcelUpload.CleanFileName(upload.FileName),
            Type = type,
            Status = ImportJobStatus.Processing,
            TotalRows = sheet.Rows.Count,
        };
        db.ImportJobs.Add(job);
        await db.SaveChangesAsync(cancellationToken);

        var counts = new Dictionary<Outcome, int>();
        var rejected = new List<ImportRejectedRow>();
        var firstRows = new Dictionary<string, int>(StringComparer.Ordinal);
        var completed = false;
        try
        {
            foreach (var source in sheet.Rows)
            {
                // İptal yalnızca satır arasında: başlayan satır (kayıt + denetim) tamamlanır ve sayılır.
                cancellationToken.ThrowIfCancellationRequested();
                var row = new Row(source.Number, [.. positions.Select(p => source.Cells[p])]);
                var errors = new RowErrors();
                var outcome = IsRepeated(row, firstRows, errors) ? null : await TryImportAsync(row, errors, importRow);
                // İzlenen kayıtlar bırakılır: binlerce satırda her kaydetme yavaşlardı, hatalı satır da sonrakini etkilerdi.
                db.ClearTracking();

                if (outcome is { } done)
                {
                    counts[done] = counts.GetValueOrDefault(done) + 1;
                }
                else
                {
                    rejected.Add(new ImportRejectedRow(row.Number, [.. row.Cells.Select(c => c.Text)], errors.Items));
                }
            }
            completed = true;
        }
        finally
        {
            // Yarıda kesilse de (istemci koptu, veritabanı hatası) o ana kadarki sonuç yazılır.
            db.ClearTracking();
            var stored = await db.ImportJobs.SingleAsync(j => j.Id == job.Id, CancellationToken.None);
            stored.SuccessRows = counts.Values.Sum();
            stored.Status = !completed ? ImportJobStatus.Failed
                : rejected.Count == 0 ? ImportJobStatus.Completed
                : ImportJobStatus.CompletedWithErrors;
            stored.ErrorReport = new ImportReport(
                counts.GetValueOrDefault(Outcome.Added), counts.GetValueOrDefault(Outcome.Updated),
                counts.GetValueOrDefault(Outcome.Restored), list?.Id, list?.Name, rejected).ToJson();
            await db.SaveChangesAsync(CancellationToken.None);
        }
        return job.Id;
    }

    /// <summary>Aynı barkod ikinci kez geçiyorsa hata yazar; ilk satır (hatalı olsa da) geçerli sayılır.</summary>
    private static bool IsRepeated(Row row, Dictionary<string, int> firstRows, RowErrors errors)
    {
        if (ImportCells.Barcode(row.Cells[0]).Value is not { } barcode || firstRows.TryAdd(barcode, row.Number))
        {
            return false;
        }
        errors.Add(ImportColumns.Barcode, DuplicateBarcodeMessage(firstRows[barcode]));
        return true;
    }

    private static async Task<Outcome?> TryImportAsync(Row row, RowErrors errors, Func<Row, RowErrors, Task<Outcome?>> importRow)
    {
        try
        {
            return await importRow(row, errors);
        }
        catch (ValidationException ex)
        {
            errors.Add(ex);
        }
        catch (Exception ex) when (ex is ConflictException or NotFoundException)
        {
            errors.Add((ImportColumn?)null, ex.Message);
        }
        return null;
    }

    /// <summary>Sunucu aktarım sırasında kapandıysa kayıt "çalışıyor" kalır. Kilit bizde olduğuna göre artık çalışmıyor.</summary>
    private Task<int> CloseAbandonedJobsAsync(CancellationToken cancellationToken) =>
        db.ImportJobs
            .Where(j => j.Status == ImportJobStatus.Processing)
            .ExecuteUpdateAsync(s => s.SetProperty(j => j.Status, ImportJobStatus.Failed), cancellationToken);
}
