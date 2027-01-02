using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Api.Hosting;

/// <summary>
/// <c>KatalogSiparis.Api migrate</c>: şemayı günceller ve çıkar. Şema değiştirme yetkisi olan hesapla elle çalıştırılır;
/// böylece sürekli çalışan API'nin veritabanı hesabı yalnızca okuyup yazar (backend/scripts/app-login.ps1).
/// </summary>
public static class MigrateCommand
{
    public const string Name = "migrate";

    public static bool IsRequested(string[] args) => args.Length > 0 && args[0] == Name;

    public static async Task<int> RunAsync(IServiceProvider services)
    {
        await using var scope = services.CreateAsyncScope();
        var database = scope.ServiceProvider.GetRequiredService<AppDbContext>().Database;
        var pending = (await database.GetPendingMigrationsAsync()).ToList();
        await database.MigrateAsync();
        Console.WriteLine(pending.Count == 0 ? "Veritabanı güncel." : $"Uygulandı: {string.Join(", ", pending)}");
        return 0;
    }
}
