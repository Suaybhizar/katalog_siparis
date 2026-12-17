using System.Globalization;
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Customers;
using KatalogSiparis.Application.Pricing;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using KatalogSiparis.Infrastructure.Persistence.Seed;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>
/// /api/v1/price-lists. Testler paylaşılan seed verisini bozmaz: kendi listelerini oluşturur, bitince siler ve
/// varsayılan listeyi seed'deki haline döndürür (DatabaseTests iki liste ve tek varsayılan bekler).
/// </summary>
[Collection(ApiTestGroup.Name)]
public sealed class PriceListsTests(ApiFactory factory) : IAsyncLifetime
{
    private const string Path = "/api/v1/price-lists";
    private const string StaleVersion = "AAAAAAAAAAA=";

    private readonly List<int> _createdLists = [];

    public Task InitializeAsync() => Task.CompletedTask;

    public async Task DisposeAsync()
    {
        await using var scope = factory.Services.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();

        var seedDefault = await db.PriceLists.SingleAsync(p => p.Name == SeedData.DefaultPriceList);
        if (!seedDefault.IsDefault)
        {
            foreach (var other in await db.PriceLists.Where(p => p.IsDefault).ToListAsync())
            {
                other.IsDefault = false;
            }
            await db.SaveChangesAsync();
            seedDefault.IsDefault = true;
            await db.SaveChangesAsync();
        }

        foreach (var customer in await db.Customers.IgnoreQueryFilters()
                     .Where(c => c.PriceListId != null && _createdLists.Contains(c.PriceListId.Value)).ToListAsync())
        {
            customer.PriceListId = null;
        }
        db.PriceListItems.RemoveRange(
            await db.PriceListItems.IgnoreQueryFilters().Where(i => _createdLists.Contains(i.PriceListId)).ToListAsync());
        db.PriceLists.RemoveRange(await db.PriceLists.Where(p => _createdLists.Contains(p.Id)).ToListAsync());
        await db.SaveChangesAsync();
    }

    // ---------- 401 / 403 ----------

    [Fact]
    public async Task Without_token_returns_401_on_every_endpoint()
    {
        using var client = factory.CreateClient();

        var responses = new[]
        {
            await client.GetAsync(Path),
            await client.GetAsync($"{Path}/1"),
            await client.PostAsJsonAsync(Path, new PriceListInput("X")),
            await client.PutAsJsonAsync($"{Path}/1", UpdateBody("X", StaleVersion)),
            await client.DeleteAsync($"{Path}/1"),
            await client.GetAsync($"{Path}/1/items"),
            await client.PutAsJsonAsync($"{Path}/1/items/1", new PriceListItemInput(1m)),
            await client.DeleteAsync($"{Path}/1/items/1"),
        };

        responses.Should().OnlyContain(r => r.StatusCode == HttpStatusCode.Unauthorized);
    }

    [Theory]
    [InlineData(UserRole.SalesRep)]
    [InlineData(UserRole.Dealer)]
    public async Task SalesRep_and_dealer_cannot_read_price_lists(UserRole role)
    {
        using var client = await factory.CreateClientAsAsync(role);

        var responses = new[]
        {
            await client.GetAsync(Path),
            await client.GetAsync($"{Path}/1"),
            await client.GetAsync($"{Path}/1/items"),
        };

        await ShouldAllBeForbiddenAsync(responses);
    }

    [Theory]
    [InlineData(UserRole.Staff)]
    [InlineData(UserRole.SalesRep)]
    [InlineData(UserRole.Dealer)]
    public async Task Non_admin_roles_get_403_on_write_endpoints(UserRole role)
    {
        using var client = await factory.CreateClientAsAsync(role);

        var responses = new[]
        {
            await client.PostAsJsonAsync(Path, new PriceListInput("X")),
            await client.PutAsJsonAsync($"{Path}/1", UpdateBody("X", StaleVersion)),
            await client.DeleteAsync($"{Path}/1"),
            await client.PutAsJsonAsync($"{Path}/1/items/1", new PriceListItemInput(1m)),
            await client.DeleteAsync($"{Path}/1/items/1"),
        };

        await ShouldAllBeForbiddenAsync(responses);
    }

    [Fact]
    public async Task Staff_can_read_lists_and_items()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());
        using var staff = await factory.CreateClientAsAsync(UserRole.Staff);

        (await staff.GetAsync(Path)).StatusCode.Should().Be(HttpStatusCode.OK);
        (await staff.GetAsync($"{Path}/{list.Id}")).StatusCode.Should().Be(HttpStatusCode.OK);
        (await staff.GetAsync($"{Path}/{list.Id}/items")).StatusCode.Should().Be(HttpStatusCode.OK);
    }

    // ---------- Liste ----------

    [Fact]
    public async Task List_puts_default_first_and_counts_items_and_customers()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var page = (await admin.GetFromJsonAsync<PagedResult<PriceListDto>>($"{Path}?pageSize=100"))!;

        page.Items[0].IsDefault.Should().BeTrue();
        page.Items[0].Name.Should().Be(SeedData.DefaultPriceList);
        page.Items.Count(i => i.IsDefault).Should().Be(1);
        var dealer = page.Items.Single(i => i.Name == SeedData.DealerPriceList);
        dealer.ItemCount.Should().BeGreaterThan(0);
        dealer.CustomerCount.Should().BeGreaterThanOrEqualTo(2);
        dealer.RowVersion.Should().NotBeEmpty();
    }

    [Theory]
    [InlineData("pageSize=101")]
    [InlineData("pageSize=0")]
    [InlineData("page=0")]
    public async Task List_with_invalid_paging_returns_400(string query)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        (await admin.GetAsync($"{Path}?{query}")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    [Fact]
    public async Task List_is_paged()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var page = (await admin.GetFromJsonAsync<PagedResult<PriceListDto>>($"{Path}?page=1&pageSize=1"))!;

        page.Items.Should().HaveCount(1);
        page.PageSize.Should().Be(1);
        page.TotalCount.Should().BeGreaterThanOrEqualTo(2);
    }

    // ---------- Detay ----------

    [Fact]
    public async Task Get_returns_list_and_unknown_id_is_404()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var from = DateTimeOffset.UtcNow.AddDays(-1);
        var to = DateTimeOffset.UtcNow.AddDays(1);
        var list = await CreateAsync(admin, NewName(), from: from, to: to);

        var dto = (await admin.GetFromJsonAsync<PriceListDto>($"{Path}/{list.Id}"))!;

        dto.IsCurrentlyValid.Should().BeTrue();
        dto.ValidFrom!.Value.Kind.Should().Be(DateTimeKind.Utc);
        dto.ValidFrom.Value.Should().BeCloseTo(from.UtcDateTime, TimeSpan.FromSeconds(1));
        dto.ItemCount.Should().Be(0);
        dto.CustomerCount.Should().Be(0);
        await ShouldBeProblemAsync(await admin.GetAsync($"{Path}/0"), HttpStatusCode.NotFound, PriceListService.NotFoundMessage);
        await ShouldBeProblemAsync(await admin.GetAsync($"{Path}/2147483646"), HttpStatusCode.NotFound, PriceListService.NotFoundMessage);
    }

    [Fact]
    public async Task Expired_and_future_lists_are_not_currently_valid()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var expired = await CreateAsync(admin, NewName(), from: DateTimeOffset.UtcNow.AddDays(-10), to: DateTimeOffset.UtcNow.AddDays(-1));
        var future = await CreateAsync(admin, NewName(), from: DateTimeOffset.UtcNow.AddDays(1));

        expired.IsCurrentlyValid.Should().BeFalse();
        future.IsCurrentlyValid.Should().BeFalse();
    }

    // ---------- Ekleme ----------

    [Fact]
    public async Task Create_returns_201_with_location_trims_name_and_writes_audit()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var name = NewName();

        var response = await admin.PostAsJsonAsync(Path, new PriceListInput($"  {name}  "));

        response.StatusCode.Should().Be(HttpStatusCode.Created);
        var dto = (await response.Content.ReadFromJsonAsync<PriceListDto>())!;
        _createdLists.Add(dto.Id);
        response.Headers.Location!.ToString().Should().EndWith($"{Path}/{dto.Id}");
        dto.Name.Should().Be(name);
        dto.IsDefault.Should().BeFalse();

        var logs = await AuditAsync(nameof(PriceList), dto.Id.ToString(CultureInfo.InvariantCulture));
        logs.Should().ContainSingle(a => a.Action == PriceListService.CreatedAction && a.UserId != null && a.NewValues!.Contains(name));
    }

    [Fact]
    public async Task Create_with_invalid_input_returns_400()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var now = DateTimeOffset.UtcNow;

        var cases = new (string Field, HttpResponseMessage Response)[]
        {
            ("Name", await admin.PostAsJsonAsync(Path, new PriceListInput("  "))),
            ("Name", await admin.PostAsJsonAsync(Path, new PriceListInput(new string('a', 101)))),
            ("ValidTo", await admin.PostAsJsonAsync(Path, new PriceListInput(NewName(), false, now, now))),
            ("ValidTo", await admin.PostAsJsonAsync(Path, new PriceListInput(NewName(), false, now.AddDays(1), now))),
        };

        foreach (var (field, response) in cases)
        {
            response.StatusCode.Should().Be(HttpStatusCode.BadRequest, field);
            (await ErrorFieldsAsync(response)).Should().Contain(field);
        }
    }

    [Fact]
    public async Task Create_with_duplicate_name_returns_409()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var name = NewName();
        await CreateAsync(admin, name);

        await ShouldBeProblemAsync(
            await admin.PostAsJsonAsync(Path, new PriceListInput(name)), HttpStatusCode.Conflict, PriceListService.DuplicateNameMessage);
        await ShouldBeProblemAsync(
            await admin.PostAsJsonAsync(Path, new PriceListInput(SeedData.DefaultPriceList)), HttpStatusCode.Conflict, PriceListService.DuplicateNameMessage);
    }

    [Fact]
    public async Task Creating_a_default_list_demotes_the_previous_default()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var created = await CreateAsync(admin, NewName(), isDefault: true);

        created.IsDefault.Should().BeTrue();
        (await DefaultListIdsAsync()).Should().BeEquivalentTo([created.Id]);
        var seed = await FindByNameAsync(admin, SeedData.DefaultPriceList);
        seed.IsDefault.Should().BeFalse();
        var logs = await AuditAsync(nameof(PriceList), seed.Id.ToString(CultureInfo.InvariantCulture));
        logs.Should().Contain(a => a.Action == PriceListService.UpdatedAction && a.NewValues!.Contains("\"IsDefault\":false"));
    }

    // ---------- Güncelleme ----------

    [Fact]
    public async Task Update_changes_fields_and_writes_audit()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());
        var newName = NewName();
        var to = DateTimeOffset.UtcNow.AddDays(30);

        var response = await admin.PutAsJsonAsync($"{Path}/{list.Id}", UpdateBody($" {newName} ", Version(list), validTo: to));

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        var dto = (await response.Content.ReadFromJsonAsync<PriceListDto>())!;
        dto.Name.Should().Be(newName);
        dto.ValidTo!.Value.Should().BeCloseTo(to.UtcDateTime, TimeSpan.FromSeconds(1));
        dto.RowVersion.Should().NotEqual(list.RowVersion);
        var logs = await AuditAsync(nameof(PriceList), list.Id.ToString(CultureInfo.InvariantCulture));
        logs.Should().Contain(a => a.Action == PriceListService.UpdatedAction && a.OldValues!.Contains(list.Name) && a.NewValues!.Contains(newName));
    }

    [Fact]
    public async Task Update_with_same_name_on_itself_is_allowed()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());

        var response = await admin.PutAsJsonAsync($"{Path}/{list.Id}", UpdateBody(list.Name, Version(list)));

        response.StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Update_with_stale_row_version_returns_409_even_if_nothing_changes()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());
        var version = Version(list);
        (await admin.PutAsJsonAsync($"{Path}/{list.Id}", UpdateBody(list.Name + " 2", version))).StatusCode.Should().Be(HttpStatusCode.OK);

        var stale = await admin.PutAsJsonAsync($"{Path}/{list.Id}", UpdateBody("Başka", version));
        var staleSame = await admin.PutAsJsonAsync($"{Path}/{list.Id}", UpdateBody(list.Name + " 2", version));

        stale.StatusCode.Should().Be(HttpStatusCode.Conflict);
        staleSame.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await admin.GetFromJsonAsync<PriceListDto>($"{Path}/{list.Id}"))!.Name.Should().Be(list.Name + " 2");
    }

    [Fact]
    public async Task Update_with_invalid_input_returns_400_and_unknown_id_404()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());
        var now = DateTimeOffset.UtcNow;

        var noVersion = await admin.PutAsJsonAsync($"{Path}/{list.Id}", new { name = "X", isDefault = false });
        var noName = await admin.PutAsJsonAsync($"{Path}/{list.Id}", UpdateBody("", Version(list)));
        var badDates = await admin.PutAsJsonAsync($"{Path}/{list.Id}", UpdateBody("X", Version(list), validFrom: now, validTo: now.AddDays(-1)));
        var unknown = await admin.PutAsJsonAsync($"{Path}/2147483646", UpdateBody("X", StaleVersion));

        noVersion.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await ErrorFieldsAsync(noVersion)).Should().Contain("RowVersion");
        noName.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        badDates.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await ErrorFieldsAsync(badDates)).Should().Contain("ValidTo");
        await ShouldBeProblemAsync(unknown, HttpStatusCode.NotFound, PriceListService.NotFoundMessage);
    }

    [Fact]
    public async Task Update_with_duplicate_name_returns_409()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var first = await CreateAsync(admin, NewName());
        var second = await CreateAsync(admin, NewName());

        var response = await admin.PutAsJsonAsync($"{Path}/{second.Id}", UpdateBody(first.Name, Version(second)));

        await ShouldBeProblemAsync(response, HttpStatusCode.Conflict, PriceListService.DuplicateNameMessage);
    }

    [Fact]
    public async Task Default_list_cannot_be_unset_via_update()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var seed = await FindByNameAsync(admin, SeedData.DefaultPriceList);

        var response = await admin.PutAsJsonAsync($"{Path}/{seed.Id}", UpdateBody(seed.Name, Version(seed), isDefault: false));

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await ErrorFieldsAsync(response)).Should().Contain("IsDefault");
        (await DefaultListIdsAsync()).Should().BeEquivalentTo([seed.Id]);
    }

    [Fact]
    public async Task Making_a_list_default_via_update_demotes_the_old_one_and_keeps_exactly_one()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());

        var response = await admin.PutAsJsonAsync($"{Path}/{list.Id}", UpdateBody(list.Name, Version(list), isDefault: true));

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        (await response.Content.ReadFromJsonAsync<PriceListDto>())!.IsDefault.Should().BeTrue();
        (await DefaultListIdsAsync()).Should().BeEquivalentTo([list.Id]);

        // Seed varsayılanı geri alınır; tek varsayılan kuralı yine korunur.
        var seed = await FindByNameAsync(admin, SeedData.DefaultPriceList);
        (await admin.PutAsJsonAsync($"{Path}/{seed.Id}", UpdateBody(seed.Name, Version(seed), isDefault: true))).StatusCode
            .Should().Be(HttpStatusCode.OK);
        (await DefaultListIdsAsync()).Should().BeEquivalentTo([seed.Id]);
    }

    // ---------- Silme ----------

    [Fact]
    public async Task Delete_removes_list_and_its_items()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());
        var productId = await ProductIdAsync(1);
        (await admin.PutAsJsonAsync($"{Path}/{list.Id}/items/{productId}", new PriceListItemInput(10m))).StatusCode.Should().Be(HttpStatusCode.OK);

        var response = await admin.DeleteAsync($"{Path}/{list.Id}");

        response.StatusCode.Should().Be(HttpStatusCode.NoContent);
        await ShouldBeProblemAsync(await admin.GetAsync($"{Path}/{list.Id}"), HttpStatusCode.NotFound, PriceListService.NotFoundMessage);
        (await DbAsync(db => db.PriceListItems.IgnoreQueryFilters().CountAsync(i => i.PriceListId == list.Id))).Should().Be(0);
        var log = (await AuditAsync(nameof(PriceList), list.Id.ToString(CultureInfo.InvariantCulture))).Single(a => a.Action == PriceListService.DeletedAction);
        log.NewValues.Should().Contain("\"DeletedItems\":1").And.Contain("\"ClearedDeletedCustomers\":0");
    }

    [Fact]
    public async Task Delete_unknown_list_returns_404()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        await ShouldBeProblemAsync(await admin.DeleteAsync($"{Path}/2147483646"), HttpStatusCode.NotFound, PriceListService.NotFoundMessage);
    }

    [Fact]
    public async Task Default_list_cannot_be_deleted()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var seed = await FindByNameAsync(admin, SeedData.DefaultPriceList);

        await ShouldBeProblemAsync(await admin.DeleteAsync($"{Path}/{seed.Id}"), HttpStatusCode.Conflict, PriceListService.DefaultDeleteMessage);

        (await admin.GetAsync($"{Path}/{seed.Id}")).StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task List_assigned_to_active_customer_cannot_be_deleted()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());
        await CreateCustomerAsync(admin, list.Id);
        await CreateCustomerAsync(admin, list.Id);

        var response = await admin.DeleteAsync($"{Path}/{list.Id}");

        await ShouldBeProblemAsync(response, HttpStatusCode.Conflict, PriceListService.AssignedMessage(2));
        (await admin.GetFromJsonAsync<PriceListDto>($"{Path}/{list.Id}"))!.CustomerCount.Should().Be(2);
    }

    [Fact]
    public async Task List_assigned_only_to_deleted_customers_is_deleted_and_customer_link_cleared()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());
        var customerId = await CreateCustomerAsync(admin, list.Id);
        (await admin.DeleteAsync($"/api/v1/customers/{customerId}")).StatusCode.Should().Be(HttpStatusCode.NoContent);
        (await admin.GetFromJsonAsync<PriceListDto>($"{Path}/{list.Id}"))!.CustomerCount.Should().Be(0);

        var response = await admin.DeleteAsync($"{Path}/{list.Id}");

        response.StatusCode.Should().Be(HttpStatusCode.NoContent);
        var customer = await DbAsync(db => db.Customers.IgnoreQueryFilters().SingleAsync(c => c.Id == customerId));
        customer.IsDeleted.Should().BeTrue();
        customer.PriceListId.Should().BeNull();
        var log = (await AuditAsync(nameof(PriceList), list.Id.ToString(CultureInfo.InvariantCulture))).Single(a => a.Action == PriceListService.DeletedAction);
        log.NewValues.Should().Contain("\"ClearedDeletedCustomers\":1");
    }

    [Fact]
    public async Task Delete_also_removes_items_of_deleted_products()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());
        var productId = await CreateProductAsync("Silinecek Ürün");
        (await admin.PutAsJsonAsync($"{Path}/{list.Id}/items/{productId}", new PriceListItemInput(5m))).StatusCode.Should().Be(HttpStatusCode.OK);
        await SoftDeleteProductAsync(productId);

        (await admin.DeleteAsync($"{Path}/{list.Id}")).StatusCode.Should().Be(HttpStatusCode.NoContent);

        (await DbAsync(db => db.PriceListItems.IgnoreQueryFilters().CountAsync(i => i.PriceListId == list.Id))).Should().Be(0);
    }

    // ---------- Kalemler ----------

    [Fact]
    public async Task Upsert_adds_then_updates_single_row_and_returns_money_as_string()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());
        var productId = await ProductIdAsync(1);

        var first = await admin.PutAsJsonAsync($"{Path}/{list.Id}/items/{productId}", new PriceListItemInput(89.9m));
        var second = await admin.PutAsJsonAsync($"{Path}/{list.Id}/items/{productId}", new { price = "95.50" });

        first.StatusCode.Should().Be(HttpStatusCode.OK);
        var firstJson = await first.Content.ReadFromJsonAsync<JsonElement>();
        firstJson.GetProperty("price").ValueKind.Should().Be(JsonValueKind.String);
        firstJson.GetProperty("price").GetString().Should().Be("89.90");
        firstJson.GetProperty("basePrice").GetString().Should().NotBeNullOrEmpty();
        firstJson.GetProperty("productId").GetInt32().Should().Be(productId);
        second.StatusCode.Should().Be(HttpStatusCode.OK);
        (await second.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("price").GetString().Should().Be("95.50");

        var items = (await admin.GetFromJsonAsync<PagedResult<PriceListItemDto>>($"{Path}/{list.Id}/items"))!;
        items.TotalCount.Should().Be(1);
        items.Items.Single().Price.Should().Be(95.5m);
        (await admin.GetFromJsonAsync<PriceListDto>($"{Path}/{list.Id}"))!.ItemCount.Should().Be(1);

        var logs = await AuditAsync(nameof(PriceListItem), $"{list.Id}:{productId}");
        logs.Select(a => a.Action).Should().BeEquivalentTo([PriceListService.ItemCreatedAction, PriceListService.ItemUpdatedAction]);
        logs.Single(a => a.Action == PriceListService.ItemUpdatedAction).OldValues.Should().Contain("89.9");
    }

    [Theory]
    [InlineData("0")]
    [InlineData("-5")]
    [InlineData("10.123")]
    [InlineData("1000000.01")]
    [InlineData("abc")]
    public async Task Upsert_with_invalid_price_returns_400(string price)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());
        var productId = await ProductIdAsync(1);

        var response = await admin.PutAsJsonAsync($"{Path}/{list.Id}/items/{productId}", new { price });

        response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await admin.GetFromJsonAsync<PriceListDto>($"{Path}/{list.Id}"))!.ItemCount.Should().Be(0);
    }

    [Fact]
    public async Task Upsert_accepts_maximum_price_and_inactive_product()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());
        var inactiveId = await CreateProductAsync("Pasif Ürün", isActive: false);

        var response = await admin.PutAsJsonAsync($"{Path}/{list.Id}/items/{inactiveId}", new { price = "1000000.00" });

        response.StatusCode.Should().Be(HttpStatusCode.OK);
    }

    [Fact]
    public async Task Upsert_unknown_list_deleted_or_unknown_product_returns_404()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());
        var deletedProductId = await CreateProductAsync("Silinmiş Ürün");
        await SoftDeleteProductAsync(deletedProductId);
        var productId = await ProductIdAsync(1);
        var body = new PriceListItemInput(10m);

        await ShouldBeProblemAsync(await admin.PutAsJsonAsync($"{Path}/2147483646/items/{productId}", body), HttpStatusCode.NotFound, PriceListService.NotFoundMessage);
        await ShouldBeProblemAsync(await admin.PutAsJsonAsync($"{Path}/{list.Id}/items/2147483646", body), HttpStatusCode.NotFound, PriceListService.ProductNotFoundMessage);
        await ShouldBeProblemAsync(await admin.PutAsJsonAsync($"{Path}/{list.Id}/items/{deletedProductId}", body), HttpStatusCode.NotFound, PriceListService.ProductNotFoundMessage);
    }

    [Fact]
    public async Task Items_of_deleted_products_are_hidden_from_list_and_counts()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());
        var keep = await ProductIdAsync(1);
        var gone = await CreateProductAsync("Kaybolacak Ürün");
        await admin.PutAsJsonAsync($"{Path}/{list.Id}/items/{keep}", new PriceListItemInput(10m));
        await admin.PutAsJsonAsync($"{Path}/{list.Id}/items/{gone}", new PriceListItemInput(11m));
        await SoftDeleteProductAsync(gone);

        var items = (await admin.GetFromJsonAsync<PagedResult<PriceListItemDto>>($"{Path}/{list.Id}/items"))!;

        items.Items.Select(i => i.ProductId).Should().BeEquivalentTo([keep]);
        (await admin.GetFromJsonAsync<PriceListDto>($"{Path}/{list.Id}"))!.ItemCount.Should().Be(1);
    }

    [Fact]
    public async Task Items_list_is_ordered_by_name_and_searches_turkish_insensitive()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());
        var onarici = await ProductIdByNameAsync("Şampuan Onarıcı 400 ml");
        var sivi = await ProductIdByNameAsync("Sıvı Sabun 1 L");
        await admin.PutAsJsonAsync($"{Path}/{list.Id}/items/{sivi}", new PriceListItemInput(10m));
        await admin.PutAsJsonAsync($"{Path}/{list.Id}/items/{onarici}", new PriceListItemInput(20m));

        var all = (await admin.GetFromJsonAsync<PagedResult<PriceListItemDto>>($"{Path}/{list.Id}/items"))!;
        var byTurkish = (await admin.GetFromJsonAsync<PagedResult<PriceListItemDto>>($"{Path}/{list.Id}/items?q={Uri.EscapeDataString("ŞAMPUAN ONARICI")}"))!;
        var byAscii = (await admin.GetFromJsonAsync<PagedResult<PriceListItemDto>>($"{Path}/{list.Id}/items?q=sampuan"))!;
        var none = (await admin.GetFromJsonAsync<PagedResult<PriceListItemDto>>($"{Path}/{list.Id}/items?q=yokboyleurun"))!;

        all.Items.Select(i => i.ProductId).Should().Equal(sivi, onarici); // S, Ş'den önce
        byTurkish.Items.Select(i => i.ProductId).Should().Equal(onarici);
        byAscii.Items.Select(i => i.ProductId).Should().Equal(onarici);
        none.TotalCount.Should().Be(0);
        all.Items.Should().OnlyContain(i => i.Barcode != "" && i.BrandName != "");
    }

    [Fact]
    public async Task Items_list_validates_paging_search_length_and_list_existence()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());

        (await admin.GetAsync($"{Path}/{list.Id}/items?pageSize=101")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await admin.GetAsync($"{Path}/{list.Id}/items?page=0")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await admin.GetAsync($"{Path}/{list.Id}/items?q={new string('a', 101)}")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
        await ShouldBeProblemAsync(await admin.GetAsync($"{Path}/2147483646/items"), HttpStatusCode.NotFound, PriceListService.NotFoundMessage);
    }

    [Fact]
    public async Task Delete_item_removes_it_then_404()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var list = await CreateAsync(admin, NewName());
        var productId = await ProductIdAsync(1);
        await admin.PutAsJsonAsync($"{Path}/{list.Id}/items/{productId}", new PriceListItemInput(10m));

        var deleted = await admin.DeleteAsync($"{Path}/{list.Id}/items/{productId}");
        var again = await admin.DeleteAsync($"{Path}/{list.Id}/items/{productId}");
        var noList = await admin.DeleteAsync($"{Path}/2147483646/items/{productId}");

        deleted.StatusCode.Should().Be(HttpStatusCode.NoContent);
        await ShouldBeProblemAsync(again, HttpStatusCode.NotFound, PriceListService.ItemNotFoundMessage);
        await ShouldBeProblemAsync(noList, HttpStatusCode.NotFound, PriceListService.NotFoundMessage);
        (await AuditAsync(nameof(PriceListItem), $"{list.Id}:{productId}")).Should().Contain(a => a.Action == PriceListService.ItemDeletedAction);
    }

    // ---------- Yardımcılar ----------

    private static string NewName() => "Test Listesi " + Guid.NewGuid().ToString("N")[..12];

    private static string Version(PriceListDto list) => Convert.ToBase64String(list.RowVersion);

    private static object UpdateBody(
        string name, string rowVersion, bool isDefault = false, DateTimeOffset? validFrom = null, DateTimeOffset? validTo = null) =>
        new { name, isDefault, validFrom, validTo, rowVersion };

    private async Task<PriceListDto> CreateAsync(
        HttpClient admin, string name, bool isDefault = false, DateTimeOffset? from = null, DateTimeOffset? to = null)
    {
        var response = await admin.PostAsJsonAsync(Path, new PriceListInput(name, isDefault, from, to));
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        var dto = (await response.Content.ReadFromJsonAsync<PriceListDto>())!;
        _createdLists.Add(dto.Id);
        return dto;
    }

    private static async Task<PriceListDto> FindByNameAsync(HttpClient admin, string name) =>
        (await admin.GetFromJsonAsync<PagedResult<PriceListDto>>($"{Path}?pageSize=100"))!.Items.Single(i => i.Name == name);

    private static async Task<int> CreateCustomerAsync(HttpClient admin, int priceListId)
    {
        var code = "P" + Guid.NewGuid().ToString("N")[..10].ToUpperInvariant();
        var response = await admin.PostAsJsonAsync("/api/v1/customers", new CustomerInput(code, "Liste Test Müşterisi", PriceListId: priceListId));
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        return (await response.Content.ReadFromJsonAsync<CustomerDto>())!.Id;
    }

    private static async Task ShouldAllBeForbiddenAsync(IEnumerable<HttpResponseMessage> responses)
    {
        foreach (var response in responses)
        {
            response.StatusCode.Should().Be(HttpStatusCode.Forbidden);
            (await response.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be("Bu işlem için yetkiniz yok.");
        }
    }

    private static async Task ShouldBeProblemAsync(HttpResponseMessage response, HttpStatusCode status, string title)
    {
        response.StatusCode.Should().Be(status);
        (await response.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be(title);
    }

    // Hata anahtarları büyük/küçük harf farkıyla gelebilir; karşılaştırma için baş harf büyütülür.
    private static async Task<string[]> ErrorFieldsAsync(HttpResponseMessage response)
    {
        var json = await response.Content.ReadFromJsonAsync<JsonElement>();
        return [.. json.GetProperty("errors").EnumerateObject().Select(p => char.ToUpperInvariant(p.Name[0]) + p.Name[1..])];
    }

    private async Task<T> DbAsync<T>(Func<AppDbContext, Task<T>> query)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await query(scope.ServiceProvider.GetRequiredService<AppDbContext>());
    }

    private Task<List<AuditLog>> AuditAsync(string entity, string entityId) =>
        DbAsync(db => db.AuditLogs.Where(a => a.Entity == entity && a.EntityId == entityId).ToListAsync());

    private Task<int[]> DefaultListIdsAsync() =>
        DbAsync(db => db.PriceLists.Where(p => p.IsDefault).Select(p => p.Id).ToArrayAsync());

    private Task<int> ProductIdAsync(int no)
    {
        var barcode = SeedData.Products.Single(p => p.No == no).Barcode;
        return DbAsync(db => db.Products.Where(p => p.Barcode == barcode).Select(p => p.Id).SingleAsync());
    }

    private Task<int> ProductIdByNameAsync(string name) =>
        DbAsync(db => db.Products.Where(p => p.Name == name).Select(p => p.Id).SingleAsync());

    private Task<int> CreateProductAsync(string name, bool isActive = true) => DbAsync(async db =>
    {
        var template = await db.Products.FirstAsync(p => p.Barcode == SeedData.Products[0].Barcode);
        var product = new Product
        {
            Barcode = "8698" + Random.Shared.NextInt64(100_000_000, 999_999_999).ToString(CultureInfo.InvariantCulture),
            Name = name,
            Unit = "Adet",
            BrandId = template.BrandId,
            CategoryId = template.CategoryId,
            BasePrice = 10m,
            VatRate = 20m,
            IsActive = isActive,
        };
        db.Products.Add(product);
        await db.SaveChangesAsync();
        return product.Id;
    });

    private Task<int> SoftDeleteProductAsync(int id) => DbAsync(async db =>
    {
        var product = await db.Products.SingleAsync(p => p.Id == id);
        db.Products.Remove(product); // interceptor soft delete'e çevirir
        return await db.SaveChangesAsync();
    });
}
