using Microsoft.Extensions.FileProviders;

namespace KatalogSiparis.Api.Hosting;

/// <summary>
/// "Web:RootPath" doluysa Flutter web derlemesini (build/web) API ile aynı adresten sunar. Böylece oturum çerezi
/// SameSite=Strict kalır ve CORS gerekmez. Derleme: <c>flutter build web --release --csp --no-web-resources-cdn</c>.
/// </summary>
public static class WebAppSetup
{
    public const string SectionName = "Web:RootPath";

    /// <summary>
    /// 'wasm-unsafe-eval' yalnızca WebAssembly (CanvasKit) derlemesine izin verir, eval'e vermez.
    /// Flutter stilleri satır içi yazar; bu yüzden style-src gevşektir.
    /// </summary>
    public const string ContentSecurityPolicy =
        "default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; "
        + "img-src 'self' data: blob:; font-src 'self' data:; connect-src 'self'; worker-src 'self' blob:; "
        + "object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'";

    public static IApplicationBuilder UseWebApp(this IApplicationBuilder app, IConfiguration configuration, IHostEnvironment environment)
    {
        var path = configuration[SectionName];
        if (string.IsNullOrWhiteSpace(path))
        {
            return app;
        }

        var root = Path.GetFullPath(path, environment.ContentRootPath);
        if (!File.Exists(Path.Combine(root, "index.html")))
        {
            throw new InvalidOperationException($"{SectionName} klasöründe index.html yok: {root}");
        }

        var files = new PhysicalFileProvider(root);
        app.UseDefaultFiles(new DefaultFilesOptions { FileProvider = files });
        return app.UseStaticFiles(new StaticFileOptions
        {
            FileProvider = files,
            // Derleme çıktısında uzantısız dosya (NOTICES) var; klasöre yalnızca derleme konur.
            ServeUnknownFileTypes = true,
            OnPrepareResponse = ctx =>
            {
                var headers = ctx.Context.Response.Headers;
                headers.ContentSecurityPolicy = ContentSecurityPolicy;
                // Dosya adları sürüm taşımaz: her açılışta ETag ile sorulur, yeni sürüm hemen görünür.
                headers.CacheControl = "no-cache";
            },
        });
    }
}
