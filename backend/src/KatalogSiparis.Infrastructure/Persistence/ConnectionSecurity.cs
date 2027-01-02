using Microsoft.Data.SqlClient;

namespace KatalogSiparis.Infrastructure.Persistence;

/// <summary>Üretim bağlantı dizesi denetimi (ASVS 12.3): veritabanı trafiği şifreli, uzak sunucunun sertifikası doğrulanmış olmalı.</summary>
public static class ConnectionSecurity
{
    public const string EncryptMessage = "Veritabanı bağlantısında Encrypt kapatılamaz.";
    public const string CertificateMessage = "Uzak veritabanında TrustServerCertificate=True kullanılamaz; sunucuya geçerli sertifika kurun.";

    /// <summary>Sorun yoksa null. Mesaj bağlantı dizesini içermez (şifre olabilir).</summary>
    public static string? Problem(string connectionString)
    {
        var builder = new SqlConnectionStringBuilder(connectionString);
        if (builder.Encrypt == SqlConnectionEncryptOption.Optional)
        {
            return EncryptMessage;
        }
        return builder.TrustServerCertificate && !IsThisMachine(builder.DataSource) ? CertificateMessage : null;
    }

    /// <summary>Aynı bilgisayarda trafik ağa çıkmaz; SQL Server'ın kendi ürettiği sertifika yeterlidir.</summary>
    private static bool IsThisMachine(string dataSource)
    {
        var host = dataSource.Trim();
        var protocol = host.IndexOf(':', StringComparison.Ordinal);
        if (protocol > 0 && host[..protocol].ToLowerInvariant() is "tcp" or "lpc" or "np" or "admin")
        {
            host = host[(protocol + 1)..];
        }
        host = host.Split('\\', ',')[0].Trim();
        return host is "." or "127.0.0.1" or "::1"
            || host.Equals("(local)", StringComparison.OrdinalIgnoreCase)
            || host.Equals("(localdb)", StringComparison.OrdinalIgnoreCase)
            || host.Equals("localhost", StringComparison.OrdinalIgnoreCase)
            || host.Equals(Environment.MachineName, StringComparison.OrdinalIgnoreCase);
    }
}
