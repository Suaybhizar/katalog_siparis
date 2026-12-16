using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace KatalogSiparis.Infrastructure.Persistence.Seed;

/// <summary>
/// Boş veritabanını örnek veriyle doldurur. Yalnızca geliştirme ve testte çağrılır.
/// Tekrar çalıştırılırsa bir şey yapmaz (idempotent).
/// </summary>
public sealed class DevelopmentSeeder(
    AppDbContext db,
    IPasswordHasher passwordHasher,
    IOptions<SeedOptions> options,
    ILogger<DevelopmentSeeder> logger)
{
    public async Task SeedAsync(CancellationToken cancellationToken = default)
    {
        if (await db.Brands.AnyAsync(cancellationToken))
        {
            logger.LogInformation("Seed atlandı: veritabanında veri var.");
            return;
        }

        var brands = SeedData.Brands.ToDictionary(n => n, n => new Brand { Name = n });
        db.Brands.AddRange(brands.Values);

        var categories = new Dictionary<string, Category>();
        foreach (var (name, parent, sortOrder) in SeedData.Categories)
        {
            categories[name] = new Category
            {
                Name = name,
                SortOrder = sortOrder,
                Parent = parent is null ? null : categories[parent],
            };
        }
        db.Categories.AddRange(categories.Values);

        var products = SeedData.Products.ToDictionary(p => p.No, p => new Product
        {
            Barcode = p.Barcode,
            Name = p.Name,
            Brand = brands[p.Brand],
            Category = categories[p.Category],
            Unit = "Adet",
            PackSize = p.PackSize,
            VatRate = 20m,
            BasePrice = p.Price,
            ImageFileName = $"{p.Barcode}.jpg",
        });
        db.Products.AddRange(products.Values);

        var defaultList = new PriceList { Name = SeedData.DefaultPriceList, IsDefault = true };
        var dealerList = new PriceList { Name = SeedData.DealerPriceList };
        foreach (var product in products.Values)
        {
            defaultList.Items.Add(new PriceListItem { Product = product, Price = product.BasePrice });
        }
        foreach (var product in products.Values.Take(SeedData.DealerListProductCount))
        {
            dealerList.Items.Add(new PriceListItem { Product = product, Price = SeedData.DealerPrice(product.BasePrice) });
        }
        db.PriceLists.AddRange(defaultList, dealerList);

        var priceLists = new Dictionary<string, PriceList>
        {
            [defaultList.Name] = defaultList,
            [dealerList.Name] = dealerList,
        };
        var customers = SeedData.Customers.ToDictionary(c => c.Code, c => new Customer
        {
            Code = c.Code,
            Title = c.Title,
            City = c.City,
            PriceList = c.PriceList is null ? null : priceLists[c.PriceList],
        });
        db.Customers.AddRange(customers.Values);

        foreach (var (code, productNo, price) in SeedData.CustomerPrices)
        {
            db.CustomerProductPrices.Add(new CustomerProductPrice
            {
                Customer = customers[code],
                Product = products[productNo],
                Price = price,
            });
        }

        AddUsers(customers);

        await db.SaveChangesAsync(cancellationToken);
        logger.LogInformation(
            "Seed tamamlandı: {Brands} marka, {Categories} kategori, {Products} ürün, {Customers} müşteri.",
            brands.Count, categories.Count, products.Count, customers.Count);
    }

    private void AddUsers(Dictionary<string, Customer> customers)
    {
        var adminPassword = options.Value.AdminPassword;
        var userPassword = options.Value.DefaultUserPassword;
        if (string.IsNullOrWhiteSpace(adminPassword) || string.IsNullOrWhiteSpace(userPassword))
        {
            // Şifre değeri asla loglanmaz; yalnızca eksik olduğu söylenir.
            logger.LogWarning(
                "Seed kullanıcıları oluşturulmadı: Seed:AdminPassword ve Seed:DefaultUserPassword user-secrets'ta tanımlı değil.");
            return;
        }

        var salesRep = NewUser("satis@katalog.local", "Örnek Satış Temsilcisi", UserRole.SalesRep, userPassword);
        db.Users.AddRange(
            NewUser("admin@katalog.local", "Sistem Yöneticisi", UserRole.Admin, adminPassword),
            NewUser("personel@katalog.local", "Örnek Personel", UserRole.Staff, userPassword),
            salesRep,
            NewUser("bayi@katalog.local", "Örnek Bayi", UserRole.Dealer, userPassword, customers["C001"]));

        foreach (var code in new[] { "C001", "C002", "C003" })
        {
            customers[code].SalesRep = salesRep;
        }
    }

    private User NewUser(string email, string fullName, UserRole role, string password, Customer? customer = null) =>
        new()
        {
            Email = email,
            FullName = fullName,
            Role = role,
            PasswordHash = passwordHasher.Hash(password),
            Customer = customer,
        };
}
