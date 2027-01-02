using Serilog.Core;
using Serilog.Events;

namespace KatalogSiparis.Api.Hosting;

/// <summary>
/// Log alanlarındaki satır sonu ve denetim karakterlerini boşluğa çevirir (ASVS 16.4.1): istemciden gelen metin, ör. adresteki
/// %0A, log dosyasına sahte satır ekleyemez.
/// </summary>
internal sealed class LogLineBreakEnricher : ILogEventEnricher
{
    public void Enrich(LogEvent logEvent, ILogEventPropertyFactory propertyFactory)
    {
        foreach (var (name, value) in logEvent.Properties.ToList())
        {
            if (value is ScalarValue { Value: string text } && text.Any(IsUnsafe))
            {
                var clean = string.Concat(text.Select(c => IsUnsafe(c) ? ' ' : c));
                logEvent.AddOrUpdateProperty(new LogEventProperty(name, new ScalarValue(clean)));
            }
        }
    }

    private static bool IsUnsafe(char c) => char.IsControl(c) || c is '\u2028' or '\u2029';
}
