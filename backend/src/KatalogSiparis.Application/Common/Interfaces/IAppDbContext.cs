using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.ChangeTracking;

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

    /// <summary>Kaydetme başarısız olursa izlenen kaydı bırakmak için (ör. Excel aktarımında sonraki satır etkilenmesin).</summary>
    EntityEntry<TEntity> Entry<TEntity>(TEntity entity) where TEntity : class;

    /// <summary>İzlenen bütün kayıtları bırakır (toplu aktarımda satırlar arasında). Kaydedilmemiş değişiklikler kaybolur.</summary>
    void ClearTracking();

    /// <summary>Benzersiz indeks ihlalinde <see cref="Exceptions.UniqueConstraintException"/> fırlatır.</summary>
    Task<int> SaveChangesAsync(CancellationToken cancellationToken = default);

    /// <summary>
    /// <paramref name="action"/> içindeki kayıtları tek işlemde (transaction) yürütür; hata olursa geri alır.
    /// Bağlantı yeniden deneme stratejisiyle uyumludur (geçici hatada <paramref name="action"/> baştan çalışabilir).
    /// </summary>
    Task ExecuteInTransactionAsync(Func<Task> action, CancellationToken cancellationToken = default);
}
