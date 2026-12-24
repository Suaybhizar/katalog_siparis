using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using FluentValidation;
using KatalogSiparis.Application.Catalog;
using KatalogSiparis.Application.Common.Exceptions;
using KatalogSiparis.Application.Common.Interfaces;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>/api/v1/brands yazma uçları.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class BrandAdminTests(ApiFactory factory) : CatalogAdminTestBase(factory)
{
    private const string Path = "/api/v1/brands";

    [Fact]
    public async Task Without_token_write_endpoints_return_401()
    {
        using var client = Factory.CreateClient();

        var responses = await CallWritesAsync(client);

        responses.Should().OnlyContain(r => r.StatusCode == HttpStatusCode.Unauthorized);
    }

    [Theory]
    [InlineData(UserRole.Staff)]
    [InlineData(UserRole.SalesRep)]
    [InlineData(UserRole.Dealer)]
    public async Task Non_admin_roles_get_403_on_write_endpoints(UserRole role)
    {
        using var client = await Factory.CreateClientAsAsync(role);

        var responses = await CallWritesAsync(client);

        responses.Should().OnlyContain(r => r.StatusCode == HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task Dealer_can_still_list_and_gets_row_version()
    {
        using var dealer = await Factory.CreateClientAsAsync(UserRole.Dealer);

        var list = await ReadAsync(await dealer.GetAsync(Path), HttpStatusCode.OK);

        list.EnumerateArray().Should().NotBeEmpty()
            .And.OnlyContain(b => !string.IsNullOrEmpty(b.GetProperty("rowVersion").GetString()));
    }

    [Fact]
    public async Task Create_update_delete_succeed_and_are_audited()
    {
        using var admin = await AdminAsync();

        var created = await ReadAsync(
            await admin.PostAsJsonAsync(Path, new BrandInput($"  Marka   {Tag}  ")), HttpStatusCode.Created);
        var id = created.GetProperty("id").GetInt32();
        created.GetProperty("name").GetString().Should().Be($"Marka {Tag}");
        var list = await admin.GetFromJsonAsync<JsonElement>(Path);
        list.EnumerateArray().Should().Contain(b => b.GetProperty("id").GetInt32() == id);

        var updated = await ReadAsync(
            await admin.PutAsJsonAsync($"{Path}/{id}", new UpdateBrandInput($"Yeni {Tag}", Version(created))),
            HttpStatusCode.OK);
        updated.GetProperty("name").GetString().Should().Be($"Yeni {Tag}");
        updated.GetProperty("rowVersion").GetString().Should().NotBe(created.GetProperty("rowVersion").GetString());

        (await admin.DeleteAsync($"{Path}/{id}")).StatusCode.Should().Be(HttpStatusCode.NoContent);
        (await DbAsync(db => db.Brands.AnyAsync(b => b.Id == id))).Should().BeFalse();

        (await AuditAsync(BrandService.CreatedAction, nameof(Brand), id)).NewValues.Should().Contain($"Marka {Tag}");
        var update = await AuditAsync(BrandService.UpdatedAction, nameof(Brand), id);
        update.OldValues.Should().Contain($"Marka {Tag}");
        update.NewValues.Should().Contain($"Yeni {Tag}");
        (await AuditAsync(BrandService.DeletedAction, nameof(Brand), id)).OldValues.Should().Contain($"Yeni {Tag}");
    }

    [Fact]
    public async Task Invalid_name_is_400()
    {
        using var admin = await AdminAsync();
        var brand = await CreateAsync(admin, $"Marka {Tag}");

        await ShouldBeInvalidAsync(await admin.PostAsJsonAsync(Path, new BrandInput("   ")), "Name");
        await ShouldBeInvalidAsync(await admin.PostAsJsonAsync(Path, new BrandInput(Tag.PadRight(101, 'a'))), "Name");
        await ShouldBeInvalidAsync(
            await admin.PutAsJsonAsync($"{Path}/{brand.Id}", new UpdateBrandInput("", brand.RowVersion)), "Name");
    }

    [Fact]
    public async Task Unknown_id_is_404()
    {
        using var admin = await AdminAsync();

        var update = await admin.PutAsJsonAsync(
            $"{Path}/{int.MaxValue}", new UpdateBrandInput($"Marka {Tag}", Convert.FromBase64String(StaleVersion)));
        var delete = await admin.DeleteAsync($"{Path}/{int.MaxValue}");

        update.StatusCode.Should().Be(HttpStatusCode.NotFound);
        delete.StatusCode.Should().Be(HttpStatusCode.NotFound);
    }

    [Fact]
    public async Task Duplicate_name_is_409_but_own_case_change_is_allowed()
    {
        using var admin = await AdminAsync();
        var first = await CreateAsync(admin, $"Marka {Tag}");
        var second = await CreateAsync(admin, $"Diğer {Tag}");

        await ShouldConflictAsync(
            await admin.PostAsJsonAsync(Path, new BrandInput($"Marka {Tag}")), BrandService.DuplicateNameMessage);
        await ShouldConflictAsync(
            await admin.PostAsJsonAsync(Path, new BrandInput($"MARKA {Tag}")), BrandService.DuplicateNameMessage);
        await ShouldConflictAsync(
            await admin.PutAsJsonAsync($"{Path}/{second.Id}", new UpdateBrandInput($"marka {Tag}", second.RowVersion)),
            BrandService.DuplicateNameMessage);

        var renamed = await ReadAsync(
            await admin.PutAsJsonAsync($"{Path}/{first.Id}", new UpdateBrandInput($"MARKA {Tag}", first.RowVersion)),
            HttpStatusCode.OK);
        renamed.GetProperty("name").GetString().Should().Be($"MARKA {Tag}");
    }

    [Fact]
    public async Task Stale_row_version_is_409()
    {
        using var admin = await AdminAsync();
        var brand = await CreateAsync(admin, $"Marka {Tag}");
        var update = new UpdateBrandInput($"Yeni {Tag}", brand.RowVersion);
        (await admin.PutAsJsonAsync($"{Path}/{brand.Id}", update)).StatusCode.Should().Be(HttpStatusCode.OK);

        var response = await admin.PutAsJsonAsync($"{Path}/{brand.Id}", update);

        response.StatusCode.Should().Be(HttpStatusCode.Conflict);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task Delete_of_used_brand_is_409_even_if_product_is_deleted(bool productDeleted)
    {
        using var admin = await AdminAsync();
        var brand = await CreateAsync(admin, $"Marka {Tag}");
        await AddProductAsync(brandId: brand.Id, deleted: productDeleted);

        var response = await admin.DeleteAsync($"{Path}/{brand.Id}");

        await ShouldConflictAsync(response, BrandService.InUseMessage(1));
    }

    [Fact]
    public async Task Product_added_during_delete_is_409()
    {
        using var admin = await AdminAsync();
        var brand = await CreateAsync(admin, $"Marka {Tag}");
        await using var scope = Factory.Services.CreateAsyncScope();
        var provider = scope.ServiceProvider;
        var db = new RacingDbContext(
            provider.GetRequiredService<AppDbContext>(), () => AddProductAsync(brandId: brand.Id));
        var service = new BrandService(
            db,
            provider.GetRequiredService<IValidator<BrandInput>>(),
            provider.GetRequiredService<IValidator<UpdateBrandInput>>(),
            provider.GetRequiredService<ICurrentUser>());

        var delete = () => service.DeleteAsync(brand.Id);

        (await delete.Should().ThrowAsync<ConflictException>()).WithMessage(BrandService.InUseMessage(1));
    }

    private static byte[] Version(JsonElement json) => json.GetProperty("rowVersion").GetBytesFromBase64();

    private static async Task<Created> CreateAsync(HttpClient admin, string name)
    {
        var json = await ReadAsync(await admin.PostAsJsonAsync(Path, new BrandInput(name)), HttpStatusCode.Created);
        return new Created(json.GetProperty("id").GetInt32(), Version(json));
    }

    private async Task<HttpResponseMessage[]> CallWritesAsync(HttpClient client) =>
    [
        await client.PostAsJsonAsync(Path, new BrandInput($"Marka {Tag}")),
        await client.PutAsJsonAsync(
            $"{Path}/{int.MaxValue}", new UpdateBrandInput($"Marka {Tag}", Convert.FromBase64String(StaleVersion))),
        await client.DeleteAsync($"{Path}/{int.MaxValue}"),
    ];

    private sealed record Created(int Id, byte[] RowVersion);
}
