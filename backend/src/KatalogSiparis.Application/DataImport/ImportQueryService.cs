using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.DataImport;

/// <summary>Aktarım geçmişi, hata raporu ve şablonlar (yetki API'de: yalnızca admin).</summary>
public sealed class ImportQueryService(IAppDbContext db, IProductSearch search, IExcelWriter writer)
{
    public const int MaxRejectedRows = 100;
    public const string NotFoundMessage = "Aktarım bulunamadı.";
    public const string NoErrorsMessage = "Bu aktarımda hatalı satır yok.";

    /// <summary>En yeni önce.</summary>
    public async Task<PagedResult<ImportJobListItemDto>> ListAsync(int page, int pageSize, CancellationToken cancellationToken = default)
    {
        Paging.Validate(page, pageSize);
        var total = await db.ImportJobs.CountAsync(cancellationToken);
        // Reddedilen satır sayısı raporun içinde; yalnızca bu sayfanın (en fazla 100) kaydı okunur.
        var jobs = await db.ImportJobs.AsNoTracking()
            .OrderByDescending(j => j.CreatedAt).ThenByDescending(j => j.Id)
            .Skip((page - 1) * pageSize)
            .Take(pageSize)
            .ToListAsync(cancellationToken);

        var items = jobs.ConvertAll(j => new ImportJobListItemDto(
            j.Id, j.FileName, j.Type.ToString(), j.Status.ToString(), j.TotalRows, j.SuccessRows,
            ImportReport.FromJson(j.ErrorReport).Rejected.Count, AsUtc(j.CreatedAt)));
        return new PagedResult<ImportJobListItemDto>(items, page, pageSize, total);
    }

    public async Task<ImportJobDto> GetAsync(int id, CancellationToken cancellationToken = default)
    {
        var job = await FindAsync(id, cancellationToken);
        var report = ImportReport.FromJson(job.ErrorReport);
        return new ImportJobDto(
            job.Id, job.FileName, job.Type.ToString(), job.Status.ToString(), job.TotalRows, job.SuccessRows,
            report.Rejected.Count, AsUtc(job.CreatedAt), report.Added, report.Updated, report.Restored,
            report.PriceListId, report.PriceListName, [.. report.Rejected.Take(MaxRejectedRows)]);
    }

    /// <summary>Reddedilen satırların tamamı; düzeltilip yeniden yüklenebilir.</summary>
    public async Task<byte[]> ErrorWorkbookAsync(int id, CancellationToken cancellationToken = default)
    {
        var job = await FindAsync(id, cancellationToken);
        var report = ImportReport.FromJson(job.ErrorReport);
        return report.Rejected.Count == 0
            ? throw new NotFoundException(NoErrorsMessage)
            : writer.Write(ImportWorkbooks.Errors(job.Type, report));
    }

    public async Task<byte[]> TemplateAsync(ImportJobType type, CancellationToken cancellationToken = default)
    {
        List<string> brands = [];
        List<Category> categories = [];
        if (type == ImportJobType.Product)
        {
            brands = await search.OrderBrandsByName(db.Brands.AsNoTracking()).Select(b => b.Name).ToListAsync(cancellationToken);
            categories = await db.Categories.AsNoTracking().ToListAsync(cancellationToken);
        }
        return writer.Write(ImportWorkbooks.Template(type, brands, categories));
    }

    private async Task<ImportJob> FindAsync(int id, CancellationToken cancellationToken) =>
        await db.ImportJobs.AsNoTracking().SingleOrDefaultAsync(j => j.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFoundMessage);

    private static DateTime AsUtc(DateTime value) => DateTime.SpecifyKind(value, DateTimeKind.Utc);
}
