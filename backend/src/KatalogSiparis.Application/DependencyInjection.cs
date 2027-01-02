using FluentValidation;
using KatalogSiparis.Application.Auth;
using KatalogSiparis.Application.Catalog;
using KatalogSiparis.Application.Customers;
using KatalogSiparis.Application.DataExport;
using KatalogSiparis.Application.DataImport;
using KatalogSiparis.Application.Offline;
using KatalogSiparis.Application.Orders;
using KatalogSiparis.Application.Pricing;
using KatalogSiparis.Application.Products;
using KatalogSiparis.Application.Reports;
using KatalogSiparis.Application.Users;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.Application;

public static class DependencyInjection
{
    public static IServiceCollection AddApplication(this IServiceCollection services)
    {
        services.AddValidatorsFromAssembly(typeof(DependencyInjection).Assembly, includeInternalTypes: true);

        // Benzersiz anahtar + geri getirme kuralı yalnızca burada (D-024); API ve Excel aktarımı aynı servisi kullanır.
        services.AddScoped<ProductRegistrationService>();
        services.AddScoped<ProductAdminService>();
        services.AddScoped<ProductAdminQueryService>();
        services.AddScoped<CustomerRegistrationService>();
        services.AddScoped<ProductImageService>();

        // Nesne bazlı müşteri yetkisi tek yerde (D-036).
        services.AddScoped<CustomerAccess>();

        services.AddScoped<PriceResolver>();
        services.AddScoped<CatalogQueryService>();
        services.AddScoped<BrandService>();
        services.AddScoped<CategoryService>();

        services.AddScoped<AuthService>();
        services.AddScoped<SessionGuard>();
        services.AddScoped<UserService>();
        services.AddScoped<FirstAdminService>();
        services.AddScoped<CustomerService>();
        services.AddScoped<CustomerAnonymizer>();
        services.AddScoped<PriceListService>();
        services.AddScoped<CustomerPriceService>();
        services.AddScoped<ImportService>();
        services.AddScoped<ImportQueryService>();
        services.AddScoped<OrderService>();
        services.AddScoped<OrderCreationService>();
        services.AddScoped<ReportService>();
        services.AddScoped<ExportService>();
        services.AddScoped<OfflinePriceService>();
        return services;
    }
}
