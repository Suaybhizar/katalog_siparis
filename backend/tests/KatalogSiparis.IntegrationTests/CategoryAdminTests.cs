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

/// <summary>/api/v1/categories yazma uçları.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class CategoryAdminTests(ApiFactory factory) : CatalogAdminTestBase(factory)
{
    private const string Path = "/api/v1/categories";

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
            .And.OnlyContain(c => !string.IsNullOrEmpty(c.GetProperty("rowVersion").GetString()));
    }

    [Fact]
    public async Task Create_update_delete_succeed_and_are_audited()
    {
        using var admin = await AdminAsync();
        var parent = await CreateAsync(admin, $"Üst {Tag}");

        var created = await ReadAsync(
            await admin.PostAsJsonAsync(Path, new CategoryInput($" Alt   {Tag} ", parent.Id, 5)), HttpStatusCode.Created);
        var id = created.GetProperty("id").GetInt32();
        created.GetProperty("name").GetString().Should().Be($"Alt {Tag}");
        created.GetProperty("parentId").GetInt32().Should().Be(parent.Id);
        created.GetProperty("sortOrder").GetInt32().Should().Be(5);

        var updated = await ReadAsync(
            await admin.PutAsJsonAsync($"{Path}/{id}", new UpdateCategoryInput($"Yeni {Tag}", null, 9, Version(created))),
            HttpStatusCode.OK);
        updated.GetProperty("name").GetString().Should().Be($"Yeni {Tag}");
        updated.GetProperty("parentId").ValueKind.Should().Be(JsonValueKind.Null);
        updated.GetProperty("sortOrder").GetInt32().Should().Be(9);
        updated.GetProperty("rowVersion").GetString().Should().NotBe(created.GetProperty("rowVersion").GetString());

        (await admin.DeleteAsync($"{Path}/{id}")).StatusCode.Should().Be(HttpStatusCode.NoContent);
        (await DbAsync(db => db.Categories.AnyAsync(c => c.Id == id))).Should().BeFalse();

        (await AuditAsync(CategoryService.CreatedAction, nameof(Category), id)).NewValues.Should().Contain($"Alt {Tag}");
        var update = await AuditAsync(CategoryService.UpdatedAction, nameof(Category), id);
        update.OldValues.Should().Contain($"Alt {Tag}");
        update.NewValues.Should().Contain($"Yeni {Tag}");
        (await AuditAsync(CategoryService.DeletedAction, nameof(Category), id)).OldValues.Should().Contain($"Yeni {Tag}");
    }

    [Fact]
    public async Task Invalid_input_is_400()
    {
        using var admin = await AdminAsync();
        var category = await CreateAsync(admin, $"Kategori {Tag}");

        await ShouldBeInvalidAsync(await admin.PostAsJsonAsync(Path, new CategoryInput(" ", null)), "Name");
        await ShouldBeInvalidAsync(
            await admin.PostAsJsonAsync(Path, new CategoryInput(Tag.PadRight(101, 'a'), null)), "Name");
        await ShouldBeInvalidAsync(await admin.PostAsJsonAsync(Path, new CategoryInput($"A > {Tag}", null)), "Name");
        await ShouldBeInvalidAsync(
            await admin.PostAsJsonAsync(Path, new CategoryInput($"Sıra {Tag}", null, -1)), "SortOrder");
        await ShouldBeInvalidAsync(
            await admin.PostAsJsonAsync(Path, new CategoryInput($"Alt {Tag}", int.MaxValue)), "ParentId");
        await ShouldBeInvalidAsync(
            await admin.PutAsJsonAsync(
                $"{Path}/{category.Id}", new UpdateCategoryInput($"Alt {Tag}", int.MaxValue, 0, category.RowVersion)),
            "ParentId");
    }

    [Fact]
    public async Task Move_under_itself_or_descendant_is_400()
    {
        using var admin = await AdminAsync();
        var root = await CreateAsync(admin, $"Kök {Tag}");
        var child = await CreateAsync(admin, $"Çocuk {Tag}", root.Id);
        var grandChild = await CreateAsync(admin, $"Torun {Tag}", child.Id);

        foreach (var parentId in new[] { root.Id, child.Id, grandChild.Id })
        {
            var response = await admin.PutAsJsonAsync(
                $"{Path}/{root.Id}", new UpdateCategoryInput($"Kök {Tag}", parentId, 0, root.RowVersion));

            var problem = await ReadAsync(response, HttpStatusCode.BadRequest);
            problem.GetProperty("errors").GetProperty("ParentId")[0].GetString()
                .Should().Be(CategoryService.OwnDescendantMessage);
        }
    }

    [Fact]
    public async Task Unknown_id_is_404()
    {
        using var admin = await AdminAsync();

        var update = await admin.PutAsJsonAsync(
            $"{Path}/{int.MaxValue}",
            new UpdateCategoryInput($"Kategori {Tag}", null, 0, Convert.FromBase64String(StaleVersion)));
        var delete = await admin.DeleteAsync($"{Path}/{int.MaxValue}");

        update.StatusCode.Should().Be(HttpStatusCode.NotFound);
        delete.StatusCode.Should().Be(HttpStatusCode.NotFound);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task Duplicate_name_under_same_parent_is_409(bool underParent)
    {
        using var admin = await AdminAsync();
        int? parentId = underParent ? (await CreateAsync(admin, $"Üst {Tag}")).Id : null;
        var first = await CreateAsync(admin, $"Ruj {Tag}", parentId);
        var second = await CreateAsync(admin, $"Diğer {Tag}", parentId);

        await ShouldConflictAsync(
            await admin.PostAsJsonAsync(Path, new CategoryInput($"Ruj {Tag}", parentId)),
            CategoryService.DuplicateNameMessage);
        await ShouldConflictAsync(
            await admin.PostAsJsonAsync(Path, new CategoryInput($"RUJ {Tag}", parentId)),
            CategoryService.DuplicateNameMessage);
        await ShouldConflictAsync(
            await admin.PutAsJsonAsync(
                $"{Path}/{second.Id}", new UpdateCategoryInput($"Ruj {Tag}", parentId, 0, second.RowVersion)),
            CategoryService.DuplicateNameMessage);

        // İ/i: veritabanı harmanlaması bu ikisini ayrı sayabilir.
        await CreateAsync(admin, $"Cilt Bakimi {Tag}", parentId);
        await ShouldConflictAsync(
            await admin.PostAsJsonAsync(Path, new CategoryInput($"CİLT BAKIMI {Tag}", parentId)),
            CategoryService.DuplicateNameMessage);

        var renamed = await ReadAsync(
            await admin.PutAsJsonAsync(
                $"{Path}/{first.Id}", new UpdateCategoryInput($"RUJ {Tag}", parentId, 0, first.RowVersion)),
            HttpStatusCode.OK);
        renamed.GetProperty("name").GetString().Should().Be($"RUJ {Tag}");
    }

    [Fact]
    public async Task Same_name_under_different_parent_is_allowed()
    {
        using var admin = await AdminAsync();
        var first = await CreateAsync(admin, $"Üst A {Tag}");
        var second = await CreateAsync(admin, $"Üst B {Tag}");

        await CreateAsync(admin, $"Ortak {Tag}", first.Id);
        await CreateAsync(admin, $"Ortak {Tag}", second.Id);
        await CreateAsync(admin, $"Ortak {Tag}");
    }

    [Fact]
    public async Task Stale_row_version_is_409()
    {
        using var admin = await AdminAsync();
        var category = await CreateAsync(admin, $"Kategori {Tag}");
        var update = new UpdateCategoryInput($"Yeni {Tag}", null, 0, category.RowVersion);
        (await admin.PutAsJsonAsync($"{Path}/{category.Id}", update)).StatusCode.Should().Be(HttpStatusCode.OK);

        var response = await admin.PutAsJsonAsync($"{Path}/{category.Id}", update);

        response.StatusCode.Should().Be(HttpStatusCode.Conflict);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task Delete_of_used_category_is_409_even_if_product_is_deleted(bool productDeleted)
    {
        using var admin = await AdminAsync();
        var category = await CreateAsync(admin, $"Kategori {Tag}");
        await AddProductAsync(categoryId: category.Id, deleted: productDeleted);

        var response = await admin.DeleteAsync($"{Path}/{category.Id}");

        await ShouldConflictAsync(response, CategoryService.InUseMessage(1));
    }

    [Fact]
    public async Task Delete_of_category_with_children_is_409()
    {
        using var admin = await AdminAsync();
        var parent = await CreateAsync(admin, $"Üst {Tag}");
        await CreateAsync(admin, $"Alt {Tag}", parent.Id);

        var response = await admin.DeleteAsync($"{Path}/{parent.Id}");

        await ShouldConflictAsync(response, CategoryService.HasChildrenMessage(1));
    }

    [Fact]
    public async Task Product_added_during_delete_is_409()
    {
        using var admin = await AdminAsync();
        var category = await CreateAsync(admin, $"Kategori {Tag}");
        await using var scope = Factory.Services.CreateAsyncScope();
        var provider = scope.ServiceProvider;
        var db = new RacingDbContext(
            provider.GetRequiredService<AppDbContext>(), () => AddProductAsync(categoryId: category.Id));
        var service = new CategoryService(
            db,
            provider.GetRequiredService<IValidator<CategoryInput>>(),
            provider.GetRequiredService<IValidator<UpdateCategoryInput>>(),
            provider.GetRequiredService<ICurrentUser>());

        var delete = () => service.DeleteAsync(category.Id);

        (await delete.Should().ThrowAsync<ConflictException>()).WithMessage(CategoryService.InUseMessage(1));
    }

    private static byte[] Version(JsonElement json) => json.GetProperty("rowVersion").GetBytesFromBase64();

    private static async Task<Created> CreateAsync(HttpClient admin, string name, int? parentId = null)
    {
        var json = await ReadAsync(
            await admin.PostAsJsonAsync(Path, new CategoryInput(name, parentId)), HttpStatusCode.Created);
        return new Created(json.GetProperty("id").GetInt32(), Version(json));
    }

    private async Task<HttpResponseMessage[]> CallWritesAsync(HttpClient client) =>
    [
        await client.PostAsJsonAsync(Path, new CategoryInput($"Kategori {Tag}", null)),
        await client.PutAsJsonAsync(
            $"{Path}/{int.MaxValue}",
            new UpdateCategoryInput($"Kategori {Tag}", null, 0, Convert.FromBase64String(StaleVersion))),
        await client.DeleteAsync($"{Path}/{int.MaxValue}"),
    ];

    private sealed record Created(int Id, byte[] RowVersion);
}
