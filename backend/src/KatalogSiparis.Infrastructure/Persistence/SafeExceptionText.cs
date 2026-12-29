using System.Globalization;
using System.Text;
using Microsoft.Data.SqlClient;

namespace KatalogSiparis.Infrastructure.Persistence;

/// <summary>
/// İstisnanın loga yazılacak hali. SQL Server mesajı satırdaki değeri taşıyabilir (çakışan e-posta, sığmayan metin);
/// bu yüzden onun yerine yalnızca hata numarası yazılır (KVKK). Tür zinciri ve yığın izi korunur.
/// </summary>
public static class SafeExceptionText
{
    public static string Describe(Exception exception)
    {
        ArgumentNullException.ThrowIfNull(exception);
        var text = new StringBuilder();
        for (var current = exception; current is not null; current = current.InnerException)
        {
            text.Append(text.Length == 0 ? "" : " ---> ").Append(current.GetType().FullName).Append(": ");
            if (current is SqlException sql)
            {
                text.Append(CultureInfo.InvariantCulture, $"SQL hata {sql.Number}, durum {sql.State}");
            }
            else
            {
                text.Append(current.Message);
            }
            text.AppendLine().AppendLine(current.StackTrace);
        }
        return text.ToString();
    }
}
