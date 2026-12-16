using KatalogSiparis.Domain.Entities;

namespace KatalogSiparis.Application.Common.Interfaces;

/// <summary>
/// Veritabanına özgü ürün araması ve Türkçe sıralama (harmanlama adları sağlayıcıya bağlı olduğu için Infrastructure'da).
/// </summary>
public interface IProductSearch
{
    /// <summary>Ad veya marka adı terimi içeriyorsa ya da barkod terimle başlıyorsa. Türkçe harf ve büyük/küçük harf duyarsız; % ve _ düz karakterdir.</summary>
    IQueryable<Product> Search(IQueryable<Product> products, string term);

    /// <summary>Markaları Türkçe alfabe sırasıyla sıralar.</summary>
    IQueryable<Brand> OrderBrandsByName(IQueryable<Brand> brands);
}
