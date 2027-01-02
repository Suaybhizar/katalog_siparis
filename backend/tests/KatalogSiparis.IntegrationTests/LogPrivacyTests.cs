using System.Collections.Concurrent;
using System.Net;
using Microsoft.AspNetCore.TestHost;
using Microsoft.Extensions.DependencyInjection;
using Serilog.Core;
using Serilog.Events;

namespace KatalogSiparis.IntegrationTests;

/// <summary>SQL Server hata mesajı çakışan değeri (e-posta) içerir; log dosyasına yazılmamalı (KVKK).</summary>
[Collection(ApiTestGroup.Name)]
public sealed class LogPrivacyTests(ApiFactory factory)
{
    private const string Email = "admin@katalog.local";

    [Fact]
    public async Task Duplicate_email_is_logged_without_the_value()
    {
        var sink = new CollectingSink();
        await using var host = factory.WithWebHostBuilder(b =>
        {
            b.UseSetting("Database:MigrateAndSeedOnStartup", "false");
            b.ConfigureTestServices(s => s.AddSingleton<ILogEventSink>(sink));
        });
        using var client = host.CreateClient();

        var response = await client.GetAsync($"{ApiFactory.DuplicateUserPath}?email={Email}");

        response.StatusCode.Should().Be(HttpStatusCode.Conflict);
        var logs = sink.Events.Select(e => e.RenderMessage(null) + e.Exception).ToList();
        logs.Should().Contain(l => l.Contains("Benzersiz indeks ihlali") && l.Contains("2601"));
        logs.Should().NotContain(l => l.Contains(Email, StringComparison.OrdinalIgnoreCase));
    }

    /// <summary>Adresteki %0A çözülür; girişsiz biri log dosyasına sahte satır ekleyememeli.</summary>
    [Fact]
    public async Task Line_breaks_in_the_address_cannot_forge_a_log_line()
    {
        var sink = new CollectingSink();
        await using var host = factory.WithWebHostBuilder(b =>
        {
            b.UseSetting("Database:MigrateAndSeedOnStartup", "false");
            b.ConfigureTestServices(s => s.AddSingleton<ILogEventSink>(sink));
        });
        using var client = host.CreateClient();

        await client.GetAsync("/yok%0D%0A[INF] sahte%E2%80%A8satir");

        var logs = sink.Events.Select(e => e.RenderMessage(null)).Where(l => l.Contains("sahte")).ToList();
        logs.Should().NotBeEmpty();
        logs.Should().OnlyContain(l => l.All(c => !char.IsControl(c) && c != '\u2028'));
    }

    private sealed class CollectingSink : ILogEventSink
    {
        public ConcurrentQueue<LogEvent> Events { get; } = new();

        public void Emit(LogEvent logEvent) => Events.Enqueue(logEvent);
    }
}
