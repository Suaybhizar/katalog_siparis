using KatalogSiparis.Domain.Entities;

namespace KatalogSiparis.Application.Common.Interfaces;

/// <summary>Müşteri araması ve Türkçe sıralama; ürün aramasıyla aynı kural (D-034).</summary>
public interface ICustomerSearch
{
    /// <summary>Kod, unvan veya şehir terimi içeriyorsa ya da vergi numarası terimle başlıyorsa. Türkçe harf ve büyük/küçük harf duyarsız; % ve _ düz karakterdir.</summary>
    IQueryable<Customer> Search(IQueryable<Customer> customers, string term);

    /// <summary>Unvana göre Türkçe alfabe sırası.</summary>
    IOrderedQueryable<Customer> OrderByTitle(IQueryable<Customer> customers);
}
