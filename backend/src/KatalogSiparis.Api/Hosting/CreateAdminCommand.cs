using System.Text;
using FluentValidation;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Users;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace KatalogSiparis.Api.Hosting;

/// <summary>
/// Üretimde ilk yönetici: <c>KatalogSiparis.Api create-admin --email ... --name "..."</c>.
/// Şifre argüman olarak alınmaz (komut geçmişine ve süreç listesine düşerdi); gizli yazılır veya stdin'den okunur.
/// </summary>
public static class CreateAdminCommand
{
    public const string Name = "create-admin";

    public static bool IsRequested(string[] args) => args.Length > 0 && args[0] == Name;

    /// <summary>Çıkış kodu: 0 oluşturuldu, 1 hata.</summary>
    public static async Task<int> RunAsync(IServiceProvider services, IConfiguration configuration)
    {
        var email = configuration["email"];
        var name = configuration["name"];
        if (string.IsNullOrWhiteSpace(email) || string.IsNullOrWhiteSpace(name))
        {
            await Console.Error.WriteLineAsync($"Kullanım: {Name} --email <e-posta> --name \"<ad soyad>\"");
            return 1;
        }

        await using var scope = services.CreateAsyncScope();
        await scope.ServiceProvider.GetRequiredService<AppDbContext>().Database.MigrateAsync();
        var password = ReadPassword("Şifre: ");
        if (!Console.IsInputRedirected && ReadPassword("Şifre (tekrar): ") != password)
        {
            await Console.Error.WriteLineAsync("Şifreler aynı değil.");
            return 1;
        }

        try
        {
            var admin = await scope.ServiceProvider.GetRequiredService<FirstAdminService>().CreateAsync(email, name, password);
            Console.WriteLine($"Yönetici oluşturuldu (kullanıcı no {admin.Id}).");
            return 0;
        }
        catch (Exception ex) when (ex is ValidationException or ConflictException)
        {
            var message = ex is ValidationException invalid ? string.Join(" ", invalid.Errors.Select(e => e.ErrorMessage)) : ex.Message;
            await Console.Error.WriteLineAsync(message);
            return 1;
        }
    }

    private static string ReadPassword(string prompt)
    {
        if (Console.IsInputRedirected)
        {
            return Console.ReadLine() ?? "";
        }

        Console.Write(prompt);
        var password = new StringBuilder();
        while (Console.ReadKey(intercept: true) is var key && key.Key != ConsoleKey.Enter)
        {
            if (key.Key == ConsoleKey.Backspace)
            {
                password.Length = Math.Max(0, password.Length - 1);
            }
            else if (!char.IsControl(key.KeyChar))
            {
                password.Append(key.KeyChar);
            }
        }
        Console.WriteLine();
        return password.ToString();
    }
}
