using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Common.Interfaces;

/// <summary>Uygulama katmanının veritabanına eriştiği tek kapı.</summary>
public interface IAppDbContext
{
    DbSet<User> Users { get; }
    DbSet<RefreshToken> RefreshTokens { get; }
    DbSet<Brand> Brands { get; }
    DbSet<Category> Categories { get; }
    DbSet<Product> Products { get; }
    DbSet<PriceList> PriceLists { get; }
    DbSet<PriceListItem> PriceListItems { get; }
    DbSet<Customer> Customers { get; }
    DbSet<CustomerProductPrice> CustomerProductPrices { get; }
    DbSet<Order> Orders { get; }
    DbSet<OrderItem> OrderItems { get; }
    DbSet<OrderStatusHistory> OrderStatusHistory { get; }
    DbSet<ImportJob> ImportJobs { get; }
    DbSet<AuditLog> AuditLogs { get; }

    Task<int> SaveChangesAsync(CancellationToken cancellationToken = default);
}
