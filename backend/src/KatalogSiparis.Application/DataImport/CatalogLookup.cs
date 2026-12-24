using KatalogSiparis.Application.Catalog;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.DataImport;

/// <summary>
/// Marka ve kategori adından kimlik. Bilinmeyen ad kayıt açmaz, satır hatası olur: yazım hatası yeni marka doğurmasın.
/// </summary>
internal sealed class CatalogLookup
{
    private readonly Dictionary<string, int> _brands = [];
    private readonly List<(int Id, string[] Path)> _categories = [];

    public CatalogLookup(IEnumerable<Brand> brands, IReadOnlyCollection<Category> categories)
    {
        foreach (var brand in brands)
        {
            _brands.TryAdd(CatalogNames.Key(brand.Name), brand.Id);
        }

        var byId = categories.ToDictionary(c => c.Id);
        foreach (var category in categories)
        {
            var path = new LinkedList<string>();
            var visited = new HashSet<int>(); // bozuk veride döngüye karşı
            for (var node = category; node is not null && visited.Add(node.Id);
                 node = node.ParentId is { } parentId ? byId.GetValueOrDefault(parentId) : null)
            {
                path.AddFirst(CatalogNames.Key(node.Name));
            }
            _categories.Add((category.Id, [.. path]));
        }
    }

    public static async Task<CatalogLookup> LoadAsync(IAppDbContext db, CancellationToken cancellationToken) =>
        new(await db.Brands.AsNoTracking().ToListAsync(cancellationToken),
            await db.Categories.AsNoTracking().ToListAsync(cancellationToken));

    public Parsed<int> Brand(string name) =>
        _brands.TryGetValue(CatalogNames.Key(name), out var id)
            ? id
            : Parsed<int>.Fail($"\"{name}\" adlı marka kayıtlı değil; önce markayı ekleyin veya yazımı düzeltin.");

    /// <summary>
    /// "Alt", "Üst > Alt" veya tam yol. Tam yol eşleşmesi önceliklidir; yoksa yolun sonu eşleşen tek kategori aranır.
    /// </summary>
    public Parsed<int> Category(string name)
    {
        string[] wanted = [.. name.Split(CategoryRules.PathSeparator).Select(CatalogNames.Key)];

        var matches = _categories.Where(c => c.Path.SequenceEqual(wanted)).ToList();
        if (matches.Count == 0)
        {
            matches = [.. _categories.Where(c => c.Path.Length > wanted.Length && c.Path.AsSpan(c.Path.Length - wanted.Length).SequenceEqual(wanted))];
        }
        return matches.Count switch
        {
            1 => matches[0].Id,
            0 => Parsed<int>.Fail($"\"{name}\" adlı kategori kayıtlı değil; önce kategoriyi ekleyin veya yazımı düzeltin."),
            _ => Parsed<int>.Fail($"\"{name}\" adlı birden çok kategori var; \"Üst {CategoryRules.PathSeparator} Alt\" biçiminde yazın."),
        };
    }
}
