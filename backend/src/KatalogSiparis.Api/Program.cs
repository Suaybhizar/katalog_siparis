using KatalogSiparis.Api.Auth;
using KatalogSiparis.Api.Errors;
using KatalogSiparis.Api.Hosting;
using KatalogSiparis.Api.Images;
using KatalogSiparis.Api.Middleware;
using KatalogSiparis.Application;
using KatalogSiparis.Application.Auth;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Application.Orders;
using KatalogSiparis.Infrastructure;
using KatalogSiparis.Infrastructure.Persistence;
using KatalogSiparis.Infrastructure.Persistence.Seed;
using Microsoft.AspNetCore.StaticFiles;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.FileProviders;
using Microsoft.Extensions.Options;
using Microsoft.OpenApi;
using Serilog;

Log.Logger = new LoggerConfiguration().WriteTo.Console(formatProvider: System.Globalization.CultureInfo.InvariantCulture).CreateBootstrapLogger();

try
{
    var builder = WebApplication.CreateBuilder(args);

    builder.WebHost.ConfigureKestrel(kestrel =>
    {
        // Sunucu yazılımını duyurmaz; dosya yükleme uçları kendi sınırını [RequestSizeLimit] ile yükseltir.
        kestrel.AddServerHeader = false;
        kestrel.Limits.MaxRequestBodySize = 1024 * 1024;
    });

    builder.Host.UseSerilog((context, services, logger) => logger
        .ReadFrom.Configuration(context.Configuration)
        .ReadFrom.Services(services)
        .Enrich.FromLogContext()
        .Enrich.With<LogLineBreakEnricher>());

    builder.Services.AddApplication();
    builder.Services.AddInfrastructure(builder.Configuration);
    builder.Services.AddSingleton(new LockoutPolicy(
        builder.Configuration.GetValue("Auth:Lockout:MaxFailedAttempts", LockoutPolicy.Default.MaxFailedAttempts),
        TimeSpan.FromMinutes(builder.Configuration.GetValue("Auth:Lockout:Minutes", LockoutPolicy.Default.Duration.TotalMinutes))));
    builder.Services.Configure<ImageOptions>(builder.Configuration.GetSection(ImageOptions.SectionName));
    builder.Services.AddProductionChecks(builder.Configuration, builder.Environment);
    builder.Services.AddOptions<OrderOptions>()
        .Bind(builder.Configuration.GetSection(OrderOptions.SectionName))
        .Validate(o => o.IsValid, "Orders:SalesRepMaxDiscountRate 0 ile 100 arasında olmalıdır.")
        .ValidateOnStart();
    builder.Services.AddHttpContextAccessor();
    builder.Services.AddScoped<IImageUrlBuilder, ImageUrlBuilder>();
    builder.Services.AddScoped<IProductImageStore, ProductImageStore>();
    builder.Services.AddMediator(options => options.ServiceLifetime = ServiceLifetime.Scoped);

    // Zorunlu alan kontrolü MVC'nin İngilizce mesajlarıyla değil, FluentValidation'ın Türkçe mesajlarıyla yapılır.
    builder.Services.AddControllers(options =>
            options.SuppressImplicitRequiredAttributeForNonNullableReferenceTypes = true)
        // Enum'lar JSON'da metin: "role": "Dealer". Sayı kabul edilmez (anlamı sırayla kaymasın).
        .AddJsonOptions(options => options.JsonSerializerOptions.Converters.Add(
            new System.Text.Json.Serialization.JsonStringEnumConverter(allowIntegerValues: false)));
    builder.Services.AddAppPolicies();
    builder.Services.AddAppRateLimits(builder.Configuration);

    builder.Services.AddProblemDetails(options =>
        options.CustomizeProblemDetails = ctx =>
        {
            ctx.ProblemDetails.Extensions["traceId"] = ctx.HttpContext.TraceIdentifier;
            ProblemTitles.Translate(ctx.ProblemDetails);
        });
    builder.Services.AddExceptionHandler<GlobalExceptionHandler>();

    builder.Services.AddEndpointsApiExplorer();
    builder.Services.AddSwaggerGen(options =>
    {
        options.SwaggerDoc("v1", new() { Title = "Katalog Sipariş API", Version = "v1" });
        var xml = Path.Combine(AppContext.BaseDirectory, "KatalogSiparis.Api.xml");
        if (File.Exists(xml))
        {
            options.IncludeXmlComments(xml);
        }

        // Swagger'da "Authorize" düğmesi: giriş yanıtındaki accessToken yapıştırılır.
        options.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme
        {
            Type = SecuritySchemeType.Http,
            Scheme = "bearer",
            BearerFormat = "JWT",
            Description = "POST /api/v1/auth/login yanıtındaki accessToken.",
        });
        options.AddSecurityRequirement(document => new OpenApiSecurityRequirement
        {
            [new OpenApiSecuritySchemeReference("Bearer", document)] = [],
        });
    });

    builder.Services.Configure<RefreshCookieOptions>(builder.Configuration.GetSection(RefreshCookieOptions.SectionName));
    builder.Services.AddSingleton<RefreshCookie>();
    builder.Services.AddCors(options => options.AddPolicy(CorsPolicies.Client, policy =>
    {
        if (builder.Environment.IsDevelopment())
        {
            // Flutter web her çalıştırmada farklı localhost portu kullanır.
            policy.SetIsOriginAllowed(origin => Uri.TryCreate(origin, UriKind.Absolute, out var uri) && uri.IsLoopback);
        }
        else
        {
            policy.WithOrigins(builder.Configuration.GetSection("Cors:AllowedOrigins").Get<string[]>() ?? []);
        }

        // Kimlik bilgisi (oturum çerezi) yalnızca yukarıdaki adreslere açıktır.
        policy.AllowCredentials().AllowAnyHeader().AllowAnyMethod().WithExposedHeaders(CorrelationIdMiddleware.HeaderName);
    }));

    var app = builder.Build();

    if (CreateAdminCommand.IsRequested(args))
    {
        Environment.ExitCode = await CreateAdminCommand.RunAsync(app.Services, app.Configuration);
        return;
    }

    if (MigrateCommand.IsRequested(args))
    {
        Environment.ExitCode = await MigrateCommand.RunAsync(app.Services);
        return;
    }

    // En başta: sonraki her katman (log, istek sınırı, denetim kaydı) gerçek IP'yi görsün.
    app.UseKnownProxies(app.Configuration);
    app.UseMiddleware<CorrelationIdMiddleware>();
    app.UseSerilogRequestLogging();
    app.UseExceptionHandler();
    app.UseStatusCodePages();
    app.UseMiddleware<SecurityHeadersMiddleware>();

    if (app.Environment.IsDevelopment())
    {
        app.UseSwagger();
        app.UseSwaggerUI();
    }
    else
    {
        app.UseHsts();
    }

    app.UseHttpsRedirection();
    app.UseCors(CorsPolicies.Client);

    // Ürün görselleri anonim (tarayıcıdaki <img> Bearer gönderemez; görsel gizli değil, D-031).
    // CORS'tan sonra: Flutter web (CanvasKit) görselleri fetch ile çeker, izin başlığı gerekir.
    var imagesRoot = app.Services.GetRequiredService<IOptions<ImageOptions>>().Value.GetRootDirectory(app.Environment.ContentRootPath);
    Directory.CreateDirectory(imagesRoot);
    var imageTypes = new FileExtensionContentTypeProvider();
    imageTypes.Mappings.Clear();
    foreach (var (extension, contentType) in ImageOptions.ContentTypes)
    {
        imageTypes.Mappings[extension] = contentType;
    }
    app.UseStaticFiles(new StaticFileOptions
    {
        FileProvider = new PhysicalFileProvider(imagesRoot),
        RequestPath = ImageOptions.RequestPath,
        ContentTypeProvider = imageTypes,
        ServeUnknownFileTypes = false,
        OnPrepareResponse = ctx => ctx.Context.Response.Headers.CacheControl = "public, max-age=86400",
    });

    app.UseWebApp(app.Configuration, app.Environment);

    app.UseAuthentication();
    app.UseAuthorization();
    app.UseRateLimiter();

    app.MapHealthChecks("/health").AllowAnonymous();
    // Tüm controller'lar varsayılan olarak kimlik ister; anonim uçlar [AllowAnonymous] ile açılır.
    // (Fallback policy yerine: o, eşleşmeyen adreslere de uygulanıp 404'leri 401'e çevirirdi.)
    app.MapControllers().RequireAuthorization();

    if (app.Configuration.GetValue<bool>("Database:MigrateAndSeedOnStartup"))
    {
        await using var scope = app.Services.CreateAsyncScope();
        await scope.ServiceProvider.GetRequiredService<AppDbContext>().Database.MigrateAsync();

        // Örnek veri ve seed kullanıcıları üretime asla girmez (D-019).
        if (app.Environment.IsDevelopment())
        {
            await scope.ServiceProvider.GetRequiredService<DevelopmentSeeder>().SeedAsync();
        }
        else
        {
            app.Logger.LogInformation("Seed atlandı: ortam Development değil ({Environment}).", app.Environment.EnvironmentName);
        }
    }

    await app.RunAsync();
}
catch (Exception ex) when (ex is not HostAbortedException)
{
    Log.Fatal(ex, "Uygulama başlatılamadı.");
    throw;
}
finally
{
    await Log.CloseAndFlushAsync();
}

/// <summary>Entegrasyon testlerindeki WebApplicationFactory için.</summary>
public partial class Program;
