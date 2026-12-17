using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Infrastructure.Persistence;

/// <summary>D-034, <see cref="SqlServerProductSearch"/> ile aynı harmanlamalar ve LIKE kaçışı.</summary>
internal sealed class SqlServerCustomerSearch : ICustomerSearch
{
    private const string Escape = "\\";

    public IQueryable<Customer> Search(IQueryable<Customer> customers, string term)
    {
        var pattern = "%" + SqlServerProductSearch.EscapeLike(term) + "%";
        var collation = SqlServerProductSearch.SearchCollation;

        // VKN/TCKN içinde rastgele arama yapılmaz; yalnızca başlangıç eşleşmesi.
        return customers.Where(c =>
            EF.Functions.Like(EF.Functions.Collate(c.Code, collation), pattern, Escape)
            || EF.Functions.Like(EF.Functions.Collate(c.Title, collation), pattern, Escape)
            || (c.City != null && EF.Functions.Like(EF.Functions.Collate(c.City, collation), pattern, Escape))
            || (c.TaxNumber != null && c.TaxNumber.StartsWith(term)));
    }

    public IOrderedQueryable<Customer> OrderByTitle(IQueryable<Customer> customers) =>
        customers.OrderBy(c => EF.Functions.Collate(c.Title, SqlServerProductSearch.SortCollation)).ThenBy(c => c.Id);
}
