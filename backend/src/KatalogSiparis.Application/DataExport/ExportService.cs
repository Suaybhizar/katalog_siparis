using System.Globalization;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Common.Registration;
using KatalogSiparis.Application.Common.Time;
using KatalogSiparis.Application.Customers;
using KatalogSiparis.Application.DataImport;
using KatalogSiparis.Application.Orders;
using KatalogSiparis.Application.Pricing;
using KatalogSiparis.Application.Reports;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.DataExport;

/// <summary>
/// Excel olarak indirme (D-055). Rol yetkisi controller'da; sipariş ve müşteri sorguları ayrıca kendi kapsamlarıyla
/// (OrderAccess, CustomerAccess) daraltılır. Ürün ve fiyat dosyaları içe aktarma şablonunun sütunlarını taşır:
/// düzeltilip geri yüklenebilir. Üst sınır aşılırsa dosya eksik inmez, hata döner.
/// </summary>
public sealed class ExportService(
    IAppDbContext db,
    IExcelWriter writer,
    ReportService reports,
    CustomerAccess customerAccess,
    ICurrentUser currentUser)
{
    public const int MaxRows = 20_000;
    public const string CustomersExportedAction = "Müşteri listesi indirildi";
    public const string TooManyMessage = "Kayıt sayısı tek dosya için çok fazla; tarih aralığını daraltın.";
    public const string TooManyRecordsMessage = "Kayıt sayısı tek dosya için çok fazla.";

    private const string Total = "Toplam";

    public async Task<byte[]> ProductsAsync(CancellationToken cancellationToken = default)
    {
        var products = await db.Products.AsNoTracking()
            .OrderBy(p => p.Name).ThenBy(p => p.Id)
            .Select(p => new { p.Barcode, p.Name, Brand = p.Brand!.Name, p.CategoryId, p.Unit, p.PackSize, p.VatRate, p.BasePrice })
            .Take(MaxRows + 1)
            .ToListAsync(cancellationToken);
        EnsureFits(products.Count, TooManyRecordsMessage);
        var paths = ImportWorkbooks.PathsById(await db.Categories.AsNoTracking().ToListAsync(cancellationToken));

        return Write(ImportWorkbooks.Data(ImportJobType.Product,
            products.Select(p => Row(
                p.Barcode, p.Name, p.Brand, paths[p.CategoryId], p.Unit, Number(p.PackSize), Number(p.VatRate), Number(p.BasePrice)))));
    }

    public async Task<byte[]> PriceListAsync(int priceListId, CancellationToken cancellationToken = default)
    {
        if (!await db.PriceLists.AnyAsync(l => l.Id == priceListId, cancellationToken))
        {
            throw new NotFoundException(PriceListService.NotFoundMessage);
        }
        var items = await db.PriceListItems.AsNoTracking()
            .Where(i => i.PriceListId == priceListId)
            .OrderBy(i => i.Product!.Name).ThenBy(i => i.Id)
            .Select(i => new { i.Product!.Barcode, i.Price, i.Product.Name, Brand = i.Product.Brand!.Name })
            .Take(MaxRows + 1)
            .ToListAsync(cancellationToken);
        EnsureFits(items.Count, TooManyRecordsMessage);

        // Ad ve marka yalnızca okumak için; içe aktarma fazla sütunları yok sayar.
        return Write(ImportWorkbooks.Data(ImportJobType.Price,
            items.Select(i => Row(i.Barcode, Number(i.Price), i.Name, i.Brand)),
            ImportColumns.Name.Header, ImportColumns.Brand.Header));
    }

    public async Task<byte[]> CustomersAsync(CancellationToken cancellationToken = default)
    {
        var customers = await customerAccess.Visible()
            .OrderBy(c => c.Code)
            .Select(c => new
            {
                c.Code, c.Title, c.TaxNumber, c.TaxOffice, c.Phone, c.Email, c.Address, c.City,
                PriceList = c.PriceList != null ? c.PriceList.Name : null,
                SalesRep = c.SalesRep != null ? c.SalesRep.FullName : null,
                c.IsActive,
            })
            .Take(MaxRows + 1)
            .ToListAsync(cancellationToken);
        EnsureFits(customers.Count, TooManyRecordsMessage);

        var file = Write(new ExcelSheetContent("Müşteriler",
            ["Kod", "Unvan", "Vergi No", "Vergi Dairesi", "Telefon", "E-posta", "Adres", "Şehir", "Fiyat Listesi", "Satış Temsilcisi", "Durum"],
            [.. customers.Select(c => Row(
                c.Code, c.Title, c.TaxNumber, c.TaxOffice, c.Phone, c.Email, c.Address, c.City, c.PriceList, c.SalesRep,
                c.IsActive ? "Aktif" : "Pasif"))]));

        // KVKK: toplu kişisel veri çıkışı; kim, ne zaman, kaç kayıt. Değerler yazılmaz.
        db.AuditLogs.Add(new AuditLog
        {
            UserId = currentUser.UserId,
            Action = CustomersExportedAction,
            Entity = nameof(Customer),
            NewValues = RegistrationSupport.ToAuditJson(new { customers.Count }),
            Ip = currentUser.IpAddress,
        });
        await db.SaveChangesAsync(cancellationToken);
        return file;
    }

    /// <summary>Kullanıcının görebildiği siparişler (iptaller dahil) ve satırları. Gün Istanbul günüdür.</summary>
    public async Task<byte[]> OrdersAsync(
        DateOnly? from, DateOnly? to, OrderStatus? status, CancellationToken cancellationToken = default)
    {
        var range = ReportRange.Validate(from, to);
        var query = OrderAccess.Scope(db.Orders.AsNoTracking(), db, currentUser)
            .Where(o => o.CreatedAt >= range.StartUtc && o.CreatedAt < range.EndUtc);
        if (status is { } s)
        {
            query = query.Where(o => o.Status == s);
        }

        // Satırlar siparişlerden çoktur; sınır belleğe alınmadan önce denetlenir.
        EnsureFits(await query.CountAsync(cancellationToken), TooManyMessage);
        EnsureFits(await query.SelectMany(o => o.Items).CountAsync(cancellationToken), TooManyMessage);

        var orders = await query
            .OrderByDescending(o => o.CreatedAt).ThenByDescending(o => o.Id)
            .Select(o => new
            {
                o.OrderNumber, o.CreatedAt, o.Status, o.SubtotalExVat, o.VatTotal, o.GrandTotal, o.Note,
                Quantity = o.Items.Sum(i => (int?)i.Quantity) ?? 0,
                // Silinmiş müşterinin siparişi de okunur kalır (OrderService ile aynı).
                Customer = db.Customers.IgnoreQueryFilters().Where(c => c.Id == o.CustomerId)
                    .Select(c => new { c.Code, c.Title }).First(),
            })
            .ToListAsync(cancellationToken);
        var lines = await query
            .OrderByDescending(o => o.CreatedAt).ThenByDescending(o => o.Id)
            .SelectMany(o => o.Items.OrderBy(i => i.Id), (o, i) => new
            {
                o.OrderNumber, i.Barcode, i.ProductName, i.Quantity, i.UnitPriceExVat, i.DiscountRate, i.VatRate, i.LineTotalExVat, i.LineVat,
            })
            .ToListAsync(cancellationToken);

        return Write(
            new ExcelSheetContent("Siparişler",
                ["Sipariş No", "Tarih", "Müşteri Kodu", "Müşteri", "Durum", "Toplam Adet", "KDV Hariç", "KDV", "Genel Toplam", "Not"],
                [.. orders.Select(o => Row(
                    o.OrderNumber, DateTimeText(o.CreatedAt), o.Customer.Code, o.Customer.Title, OrderService.Label(o.Status),
                    Number(o.Quantity), Number(o.SubtotalExVat), Number(o.VatTotal), Number(o.GrandTotal), o.Note))],
                Formats: new Dictionary<int, ExcelFormat>
                {
                    [1] = ExcelFormat.DateTime, [5] = ExcelFormat.Number,
                    [6] = ExcelFormat.Money, [7] = ExcelFormat.Money, [8] = ExcelFormat.Money,
                }),
            new ExcelSheetContent("Satırlar",
                ["Sipariş No", "Barkod", "Ürün", "Adet", "Birim Fiyat (KDV hariç)", "İskonto %", "KDV %", "Tutar (KDV hariç)", "KDV"],
                [.. lines.Select(l => Row(
                    l.OrderNumber, l.Barcode, l.ProductName, Number(l.Quantity), Number(l.UnitPriceExVat),
                    Number(l.DiscountRate), Number(l.VatRate), Number(l.LineTotalExVat), Number(l.LineVat)))],
                Formats: new Dictionary<int, ExcelFormat>
                {
                    [3] = ExcelFormat.Number, [4] = ExcelFormat.Money, [5] = ExcelFormat.Number,
                    [6] = ExcelFormat.Number, [7] = ExcelFormat.Money, [8] = ExcelFormat.Money,
                }));
    }

    public async Task<byte[]> OrderSummaryAsync(DateOnly? from, DateOnly? to, CancellationToken cancellationToken = default)
    {
        var report = await reports.GetOrderSummaryAsync(from, to, cancellationToken);
        IReadOnlyList<string> totalRow = Row(Total, Number(report.TotalOrderCount), Number(report.TotalGrandTotal));
        var formats = new Dictionary<int, ExcelFormat> { [1] = ExcelFormat.Number, [2] = ExcelFormat.Money };
        return Write(
            new ExcelSheetContent("Günler", ["Gün", "Sipariş", "Toplam (KDV dahil)"],
                [.. report.Days.Select(d => Row(Day(d.Date, "dd.MM.yyyy"), Number(d.OrderCount), Number(d.GrandTotal))), totalRow],
                Formats: formats),
            new ExcelSheetContent("Aylar", ["Ay", "Sipariş", "Toplam (KDV dahil)"],
                [.. report.Months.Select(m => Row(Day(m.Month, "MM.yyyy"), Number(m.OrderCount), Number(m.GrandTotal))), totalRow],
                Formats: formats),
            new ExcelSheetContent("Durumlar", ["Durum", "Sipariş", "Toplam (KDV dahil)"],
                [.. report.ByStatus.Select(s => Row(OrderService.Label(s.Status), Number(s.OrderCount), Number(s.GrandTotal)))],
                Formats: formats));
    }

    public async Task<byte[]> CustomerSalesAsync(DateOnly? from, DateOnly? to, CancellationToken cancellationToken = default)
    {
        var report = await reports.GetAllCustomerSalesAsync(from, to, cancellationToken);
        return Write(new ExcelSheetContent("Müşteri satışları",
            ["Kod", "Müşteri", "Sipariş", "Toplam (KDV hariç)", "Toplam (KDV dahil)"],
            [
                .. report.Customers.Select(c => Row(
                    c.Code, c.Title, Number(c.OrderCount), Number(c.SubtotalExVat), Number(c.GrandTotal))),
                Row(Total, null, Number(report.TotalOrderCount), Number(report.TotalExVat), Number(report.TotalGrandTotal)),
            ],
            Formats: new Dictionary<int, ExcelFormat>
            {
                [2] = ExcelFormat.Number, [3] = ExcelFormat.Money, [4] = ExcelFormat.Money,
            }));
    }

    public async Task<byte[]> TopProductsAsync(
        DateOnly? from, DateOnly? to, string? sort, CancellationToken cancellationToken = default)
    {
        var report = await reports.GetAllTopProductsAsync(from, to, sort, cancellationToken);
        return Write(new ExcelSheetContent("En çok satanlar",
            ["Barkod", "Ürün", "Sipariş", "Adet", "Tutar (KDV hariç)"],
            [
                .. report.Products.Select(p => Row(
                    p.Barcode, p.Name, Number(p.OrderCount), Number(p.Quantity), Number(p.TotalExVat))),
                // Sipariş sayısı toplanmaz: bir sipariş birden çok üründe sayılır.
                Row(Total, null, null, Number(report.TotalQuantity), Number(report.TotalExVat)),
            ],
            Formats: new Dictionary<int, ExcelFormat>
            {
                [2] = ExcelFormat.Number, [3] = ExcelFormat.Number, [4] = ExcelFormat.Money,
            }));
    }

    private byte[] Write(params ExcelSheetContent[] sheets) => writer.Write(sheets);

    private static void EnsureFits(int count, string message)
    {
        if (count > MaxRows)
        {
            throw new ConflictException(message);
        }
    }

    private static IReadOnlyList<string> Row(params string?[] values) => [.. values.Select(v => v ?? "")];

    private static string Number(decimal value) => value.ToString(CultureInfo.InvariantCulture);

    private static string DateTimeText(DateTime utc) =>
        IstanbulTime.ToLocal(utc).ToString("yyyy-MM-ddTHH:mm:ss", CultureInfo.InvariantCulture);

    private static string Day(DateOnly day, string format) => day.ToString(format, CultureInfo.InvariantCulture);
}
