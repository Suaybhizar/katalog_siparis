using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace KatalogSiparis.Infrastructure.Persistence.Seed;

/// <summary>
/// Geliştirme veritabanını örnek veriyle doldurur. Yalnızca Development ortamında çağrılır (D-019).
/// İki bağımsız parça, ikisi de tekrar çalıştırılabilir (idempotent):
/// katalog yalnızca veritabanı boşsa yüklenir; seed kullanıcıları ise eksik olan varsa her açılışta eklenir.
/// </summary>
public sealed class DevelopmentSeeder(
    AppDbContext db,
    IPasswordHasher passwordHasher,
    IOptions<SeedOptions> options,
    ILogger<DevelopmentSeeder> logger)
{
    public async Task SeedAsync(CancellationToken cancellationToken = default)
    {
        await SeedCatalogAsync(cancellationToken);
        await EnsureUsersAsync(cancellationToken);
    }

    private async Task SeedCatalogAsync(CancellationToken cancellationToken)
    {
        if (await db.Brands.AnyAsync(cancellationToken))
        {
            logger.LogInformation("Katalog seed'i atlandı: veritabanında veri var.");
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

        await db.SaveChangesAsync(cancellationToken);
        logger.LogInformation(
            "Katalog seed'i tamamlandı: {Brands} marka, {Categories} kategori, {Products} ürün, {Customers} müşteri.",
            brands.Count, categories.Count, products.Count, customers.Count);
    }

    /// <summary>
    /// Eksik seed kullanıcılarını ekler; var olanlara dokunmaz. Katalog önceden yüklenmiş olsa da çalışır,
    /// böylece şifreler user-secrets'a sonradan girildiğinde kullanıcılar bir sonraki açılışta oluşur.
    /// </summary>
    private async Task EnsureUsersAsync(CancellationToken cancellationToken)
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

        var seedEmails = SeedData.Users.Select(u => u.Email).ToList();
        var existing = await db.Users
            .Where(u => seedEmails.Contains(u.Email))
            .Select(u => u.Email)
            .ToListAsync(cancellationToken);
        var missing = SeedData.Users.Where(u => !existing.Contains(u.Email)).ToList();
        if (missing.Count == 0)
        {
            return;
        }

        var customerCodes = SeedData.SalesRepCustomerCodes.Append(SeedData.DealerCustomerCode).Distinct().ToList();
        var customers = await db.Customers
            .Where(c => customerCodes.Contains(c.Code))
            .ToDictionaryAsync(c => c.Code, cancellationToken);

        var created = new List<string>();
        foreach (var (email, fullName, role) in missing)
        {
            Customer? customer = null;
            if (role == UserRole.Dealer && !customers.TryGetValue(SeedData.DealerCustomerCode, out customer))
            {
                logger.LogWarning(
                    "Bayi seed kullanıcısı oluşturulmadı: {Code} kodlu müşteri yok.", SeedData.DealerCustomerCode);
                continue;
            }

            var user = new User
            {
                Email = email,
                FullName = fullName,
                Role = role,
                PasswordHash = passwordHasher.Hash(role == UserRole.Admin ? adminPassword : userPassword),
                Customer = customer,
            };
            db.Users.Add(user);
            created.Add(email);

            if (role == UserRole.SalesRep)
            {
                foreach (var code in SeedData.SalesRepCustomerCodes)
                {
                    if (customers.TryGetValue(code, out var assigned) && assigned.SalesRepUserId is null)
                    {
                        assigned.SalesRep = user;
                    }
                }
            }
        }

        await db.SaveChangesAsync(cancellationToken);
        logger.LogInformation("Seed kullanıcıları oluşturuldu: {Users}.", string.Join(", ", created));
    }
}
