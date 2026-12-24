using KatalogSiparis.Application.Common.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Application.Catalog;

internal static class CategoryTree
{
    /// <summary>
    /// Kategori ve tüm alt kategorileri (her derinlik). Ağaç küçük: tamamı okunur, bellekte gezilir.
    /// Kategori yoksa boş liste.
    /// </summary>
    public static async Task<List<int>> WithDescendantsAsync(IAppDbContext db, int categoryId, CancellationToken ct)
    {
        var all = await db.Categories.AsNoTracking().Select(c => new { c.Id, c.ParentId }).ToListAsync(ct);
        var result = new List<int>();
        var pending = new Queue<int>();
        if (all.Exists(c => c.Id == categoryId))
        {
            pending.Enqueue(categoryId);
        }

        while (pending.TryDequeue(out var id))
        {
            if (result.Contains(id))
            {
                continue; // bozuk veride döngüye karşı
            }

            result.Add(id);
            foreach (var child in all.Where(c => c.ParentId == id))
            {
                pending.Enqueue(child.Id);
            }
        }

        return result;
    }
}
