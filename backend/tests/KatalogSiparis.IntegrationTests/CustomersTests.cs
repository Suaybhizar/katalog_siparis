using System.Globalization;
using System.Net;
using System.Net.Http.Json;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Customers;
using KatalogSiparis.Application.Users;
using KatalogSiparis.Domain.Entities;
using KatalogSiparis.Domain.Enums;
using KatalogSiparis.Infrastructure.Persistence;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace KatalogSiparis.IntegrationTests;

/// <summary>/api/v1/customers: nesne bazlı görünürlük, yalnızca admin yazma, KVKK denetim kaydı; /users?role filtresi.</summary>
[Collection(ApiTestGroup.Name)]
public sealed class CustomersTests(ApiFactory factory)
{
    private const string Path = "/api/v1/customers";
    private const string UsersPath = "/api/v1/users";
    private const string StaleVersion = "AAAAAAAAAAA=";

    // ---------- 401 / 403 ----------

    [Fact]
    public async Task Without_token_returns_401_on_every_endpoint()
    {
        using var client = factory.CreateClient();

        var responses = new[]
        {
            await client.GetAsync(Path),
            await client.GetAsync($"{Path}/1"),
            await client.PostAsJsonAsync(Path, new CustomerInput(NewCode(), "X")),
            await client.PutAsJsonAsync($"{Path}/1", UpdateBody("X", StaleVersion)),
            await client.DeleteAsync($"{Path}/1"),
        };

        responses.Should().OnlyContain(r => r.StatusCode == HttpStatusCode.Unauthorized);
    }

    [Theory]
    [InlineData(UserRole.Staff)]
    [InlineData(UserRole.SalesRep)]
    [InlineData(UserRole.Dealer)]
    public async Task Non_admin_roles_get_403_on_write_endpoints(UserRole role)
    {
        using var client = await factory.CreateClientAsAsync(role);
        var id = await CustomerIdAsync("C001");

        var responses = new[]
        {
            await client.PostAsJsonAsync(Path, new CustomerInput(NewCode(), "X")),
            await client.PutAsJsonAsync($"{Path}/{id}", UpdateBody("X", StaleVersion)),
            await client.DeleteAsync($"{Path}/{id}"),
        };

        foreach (var response in responses)
        {
            response.StatusCode.Should().Be(HttpStatusCode.Forbidden);
            (await response.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be("Bu işlem için yetkiniz yok.");
        }
    }

    // ---------- Nesne bazlı görünürlük ----------

    [Fact]
    public async Task Admin_and_staff_see_all_customers()
    {
        var total = await CountVisibleAsync();
        foreach (var role in new[] { UserRole.Admin, UserRole.Staff })
        {
            using var client = await factory.CreateClientAsAsync(role);
            var page = await client.GetFromJsonAsync<PagedResult<CustomerListItemDto>>($"{Path}?pageSize=100");
            page!.TotalCount.Should().BeGreaterThanOrEqualTo(total).And.BeGreaterThanOrEqualTo(5);
        }
    }

    [Fact]
    public async Task Dealer_sees_only_own_customer_and_other_detail_is_404()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var other = await CreateAsync(admin, NewCode(), "Başka Bayi Müşterisi");
        using var dealer = await factory.CreateClientAsAsync(UserRole.Dealer);
        var ownId = await CustomerIdAsync("C001");

        var page = await dealer.GetFromJsonAsync<PagedResult<CustomerListItemDto>>($"{Path}?pageSize=100");

        page!.Items.Should().ContainSingle().Which.Id.Should().Be(ownId);
        page.TotalCount.Should().Be(1);
        (await dealer.GetAsync($"{Path}/{ownId}")).StatusCode.Should().Be(HttpStatusCode.OK);
        await ShouldBeNotFoundAsync(await dealer.GetAsync($"{Path}/{other.Id}"));
    }

    [Fact]
    public async Task SalesRep_sees_only_assigned_customers_and_unassigned_detail_is_404()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var repId = await SeedUserIdAsync(UserRole.SalesRep);
        var assigned = await CreateAsync(admin, NewCode(), "Atanmış", salesRepUserId: repId);
        var unassigned = await CreateAsync(admin, NewCode(), "Atanmamış");
        using var rep = await factory.CreateClientAsAsync(UserRole.SalesRep);

        var page = await rep.GetFromJsonAsync<PagedResult<CustomerListItemDto>>($"{Path}?pageSize=100");

        page!.Items.Select(i => i.Id).Should().Contain(assigned.Id).And.NotContain(unassigned.Id);
        (await AssignedIdsAsync(repId)).Should().BeEquivalentTo(page.Items.Select(i => i.Id));
        (await rep.GetAsync($"{Path}/{assigned.Id}")).StatusCode.Should().Be(HttpStatusCode.OK);
        await ShouldBeNotFoundAsync(await rep.GetAsync($"{Path}/{unassigned.Id}"));
    }

    // ---------- Liste ----------

    [Fact]
    public async Task List_is_paged_capped_and_has_no_personal_fields()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var response = await admin.GetAsync($"{Path}?page=1&pageSize=2");
        var json = await response.Content.ReadAsStringAsync();
        var page = await response.Content.ReadFromJsonAsync<PagedResult<CustomerListItemDto>>();

        page!.Items.Should().HaveCount(2);
        page.PageSize.Should().Be(2);
        page.Items.Should().BeInAscendingOrder(i => i.Title, StringComparer.Create(CultureInfo.InvariantCulture, false));
        json.Should().NotContainEquivalentOf("taxNumber").And.NotContainEquivalentOf("phone")
            .And.NotContainEquivalentOf("email").And.NotContainEquivalentOf("address");
        page.Items.First(i => i.PriceListId is not null).PriceListName.Should().NotBeNullOrEmpty();

        (await admin.GetAsync($"{Path}?pageSize={Paging.MaxPageSize + 1}")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await admin.GetAsync($"{Path}?page=0")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await admin.GetAsync($"{Path}?q={new string('a', 101)}")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    [Fact]
    public async Task List_search_matches_code_title_city_and_tax_number_prefix_only()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var tag = Guid.NewGuid().ToString("N")[..8].ToUpperInvariant();
        var vkn = "9" + Random.Shared.NextInt64(100_000_000, 999_999_999).ToString(CultureInfo.InvariantCulture);
        var c = await CreateAsync(admin, "S" + tag, "Arama " + tag + " Ltd", city: "Şehir" + tag, taxNumber: vkn);

        async Task<int[]> Search(string q) =>
            (await admin.GetFromJsonAsync<PagedResult<CustomerListItemDto>>($"{Path}?pageSize=100&q={Uri.EscapeDataString(q)}"))!
                .Items.Select(i => i.Id).ToArray();

        (await Search("S" + tag)).Should().Contain(c.Id);
        (await Search("arama " + tag.ToLowerInvariant())).Should().Contain(c.Id);
        (await Search("Şehir" + tag)).Should().Contain(c.Id);
        (await Search(vkn[..6])).Should().Contain(c.Id);
        (await Search(vkn[3..])).Should().NotContain(c.Id, "VKN içinde rastgele arama yok");
        (await Search("yokboylebirsey" + tag)).Should().BeEmpty();
    }

    [Fact]
    public async Task List_search_ignores_turkish_letters_and_case_and_sorts_in_turkish_order()
    {
        // D-034: ürün aramasıyla aynı kural. "izmir" → "İZMİR", "sampuan" → "ŞAMPUAN", "isik" → "IŞIK".
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var tag = Guid.NewGuid().ToString("N")[..8].ToUpperInvariant();
        var izmir = await CreateAsync(admin, NewCode(), "Ç Bayi " + tag, city: "İZMİR" + tag);
        var sampuan = await CreateAsync(admin, NewCode(), "ŞAMPUAN DÜNYASI " + tag);
        var isik = await CreateAsync(admin, NewCode(), "IŞIK Kozmetik " + tag);
        var c = await CreateAsync(admin, NewCode(), "C Bayi " + tag);

        async Task<int[]> Search(string q) =>
            (await admin.GetFromJsonAsync<PagedResult<CustomerListItemDto>>($"{Path}?pageSize=100&q={Uri.EscapeDataString(q)}"))!
                .Items.Select(i => i.Id).ToArray();

        (await Search("izmir" + tag.ToLowerInvariant())).Should().Equal(izmir.Id);
        (await Search("sampuan dunyasi " + tag.ToLowerInvariant())).Should().Equal(sampuan.Id);
        (await Search("isik kozmetik " + tag.ToLowerInvariant())).Should().Equal(isik.Id);
        (await Search("%" + tag)).Should().BeEmpty("% düz karakterdir");

        // Türkçe alfabe: C < Ç < I < Ş
        (await Search(tag)).Should().Equal(c.Id, izmir.Id, isik.Id, sampuan.Id);
    }

    [Fact]
    public async Task List_filters_by_is_active()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var passive = await CreateAsync(admin, NewCode(), "Pasif Müşteri", isActive: false);

        var inactive = await admin.GetFromJsonAsync<PagedResult<CustomerListItemDto>>($"{Path}?pageSize=100&isActive=false");
        var active = await admin.GetFromJsonAsync<PagedResult<CustomerListItemDto>>($"{Path}?pageSize=100&isActive=true");

        inactive!.Items.Should().OnlyContain(i => !i.IsActive).And.Contain(i => i.Id == passive.Id);
        active!.Items.Should().OnlyContain(i => i.IsActive).And.NotContain(i => i.Id == passive.Id);
    }

    // ---------- Detay ve KVKK ----------

    [Fact]
    public async Task Detail_is_audited_without_personal_values()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var code = NewCode();
        var created = await CreateAsync(admin, code, "Denetim Müşterisi", taxNumber: "1234567890", phone: "02121112233",
            email: "gizli@ornek.com", address: "Gizli Mah. No 1");

        var detail = (await admin.GetFromJsonAsync<CustomerDto>($"{Path}/{created.Id}"))!;

        detail.TaxNumber.Should().Be("1234567890");
        detail.Phone.Should().Be("02121112233");
        detail.RowVersion.Should().NotBeEmpty();
        var json = await (await admin.GetAsync($"{Path}/{created.Id}")).Content.ReadAsStringAsync();
        json.Should().NotContainEquivalentOf("createdBy").And.NotContainEquivalentOf("updatedBy");

        await using var scope = factory.Services.CreateAsyncScope();
        var logs = await scope.ServiceProvider.GetRequiredService<AppDbContext>().AuditLogs
            .Where(a => a.Entity == nameof(Customer) && a.EntityId == created.Id.ToString(CultureInfo.InvariantCulture))
            .ToListAsync();
        var viewed = logs.Where(a => a.Action == CustomerService.ViewedAction).ToList();
        viewed.Should().HaveCount(2);
        viewed.Should().OnlyContain(a => a.OldValues == null && a.NewValues == null && a.UserId != null);
        logs.Should().Contain(a => a.Action == CustomerService.CreatedAction);
        foreach (var log in logs)
        {
            (log.OldValues + log.NewValues).Should().NotContain("1234567890").And.NotContain("02121112233")
                .And.NotContain("gizli@ornek.com").And.NotContain("Gizli Mah");
        }
    }

    [Fact]
    public async Task Failed_detail_is_not_audited_and_unknown_id_is_404()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        await ShouldBeNotFoundAsync(await admin.GetAsync($"{Path}/999999"));

        await using var scope = factory.Services.CreateAsyncScope();
        (await scope.ServiceProvider.GetRequiredService<AppDbContext>().AuditLogs
            .AnyAsync(a => a.Entity == nameof(Customer) && a.EntityId == "999999")).Should().BeFalse();
    }

    // ---------- Ekleme ----------

    [Fact]
    public async Task Admin_creates_customer_with_201_location_and_audit()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var priceListId = await PriceListIdAsync();

        var response = await admin.PostAsJsonAsync(Path, new CustomerInput("  " + NewCode() + " ", " Yeni Müşteri ", Phone: "  ", City: "Bursa", PriceListId: priceListId));

        response.StatusCode.Should().Be(HttpStatusCode.Created);
        response.Headers.Location.Should().NotBeNull();
        var dto = (await response.Content.ReadFromJsonAsync<CustomerDto>())!;
        dto.Title.Should().Be("Yeni Müşteri");
        dto.Code.Should().NotStartWith(" ");
        dto.Phone.Should().BeNull();
        dto.PriceListName.Should().NotBeNullOrEmpty();

        await using var scope = factory.Services.CreateAsyncScope();
        (await scope.ServiceProvider.GetRequiredService<AppDbContext>().AuditLogs
            .AnyAsync(a => a.Action == CustomerService.CreatedAction && a.EntityId == dto.Id.ToString(CultureInfo.InvariantCulture)))
            .Should().BeTrue();
    }

    [Fact]
    public async Task Active_duplicate_code_returns_409()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        var response = await admin.PostAsJsonAsync(Path, new CustomerInput("C001", "Kopya"));

        response.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await response.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be(CustomerRegistrationService.DuplicateMessage);
    }

    [Fact]
    public async Task Create_with_invalid_input_returns_400_with_field_errors()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        async Task<HttpValidationProblemDetails> Post(CustomerInput input)
        {
            var response = await admin.PostAsJsonAsync(Path, input);
            response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
            return (await response.Content.ReadFromJsonAsync<HttpValidationProblemDetails>())!;
        }

        (await Post(new CustomerInput("", "X"))).Errors.Should().ContainKey("Code");
        (await Post(new CustomerInput(NewCode(), ""))).Errors.Should().ContainKey("Title");
        (await Post(new CustomerInput(NewCode(), "X", TaxNumber: "123"))).Errors.Should().ContainKey("TaxNumber");
        (await Post(new CustomerInput(NewCode(), "X", Email: "bozuk"))).Errors.Should().ContainKey("Email");
        (await Post(new CustomerInput(NewCode(), "X", PriceListId: 999_999))).Errors["PriceListId"]
            .Should().Contain("Seçilen fiyat listesi bulunamadı.");
        (await Post(new CustomerInput(NewCode(), "X", SalesRepUserId: 999_999))).Errors.Should().ContainKey("SalesRepUserId");
        (await Post(new CustomerInput(NewCode(), "X", SalesRepUserId: await SeedUserIdAsync(UserRole.Staff)))).Errors
            .Should().ContainKey("SalesRepUserId", "temsilci olmayan kullanıcı atanamaz");
    }

    [Fact]
    public async Task Inactive_sales_rep_cannot_be_assigned_on_create_or_update()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var inactiveRep = await factory.CreateUserAsync(TestAuth.NewPassword(), UserRole.SalesRep, isActive: false);
        var existing = await CreateAsync(admin, NewCode(), "Atama Denemesi");

        var create = await admin.PostAsJsonAsync(Path, new CustomerInput(NewCode(), "X", SalesRepUserId: inactiveRep.Id));
        var update = await admin.PutAsJsonAsync($"{Path}/{existing.Id}",
            UpdateBody("X", Convert.ToBase64String(existing.RowVersion), salesRepUserId: inactiveRep.Id));

        foreach (var response in new[] { create, update })
        {
            response.StatusCode.Should().Be(HttpStatusCode.BadRequest);
            (await response.Content.ReadFromJsonAsync<HttpValidationProblemDetails>())!.Errors.Should().ContainKey("SalesRepUserId");
        }
    }

    [Fact]
    public async Task Customer_stays_editable_after_its_sales_rep_is_deactivated()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var rep = await factory.CreateUserAsync(TestAuth.NewPassword(), UserRole.SalesRep);
        var customer = await CreateAsync(admin, NewCode(), "Eski Temsilci", salesRepUserId: rep.Id);

        var repDto = (await admin.GetFromJsonAsync<UserDto>($"{UsersPath}/{rep.Id}"))!;
        (await admin.PutAsJsonAsync($"{UsersPath}/{rep.Id}",
            new { fullName = repDto.FullName, role = "SalesRep", isActive = false, rowVersion = repDto.RowVersion }))
            .StatusCode.Should().Be(HttpStatusCode.OK);

        // Aynı (artık pasif) temsilci kalırken başka alan düzenlenebilir.
        var update = await admin.PutAsJsonAsync($"{Path}/{customer.Id}",
            UpdateBody("Yeni Unvan", Convert.ToBase64String(customer.RowVersion), salesRepUserId: rep.Id));
        update.StatusCode.Should().Be(HttpStatusCode.OK);
        var updated = (await update.Content.ReadFromJsonAsync<CustomerDto>())!;
        updated.Title.Should().Be("Yeni Unvan");
        updated.SalesRepUserId.Should().Be(rep.Id);

        // Ama pasif temsilci başka bir müşteriye yeni atanamaz.
        var other = await CreateAsync(admin, NewCode(), "Başka Müşteri");
        (await admin.PutAsJsonAsync($"{Path}/{other.Id}",
            UpdateBody("Başka Müşteri", Convert.ToBase64String(other.RowVersion), salesRepUserId: rep.Id)))
            .StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    // ---------- Güncelleme ----------

    [Fact]
    public async Task Admin_updates_customer_but_code_is_unchanged_and_audit_has_no_personal_values()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var created = await CreateAsync(admin, NewCode(), "Eski Unvan");
        var repId = await SeedUserIdAsync(UserRole.SalesRep);
        var priceListId = await PriceListIdAsync();

        var response = await admin.PutAsJsonAsync($"{Path}/{created.Id}", new
        {
            code = "DEGISTIRILEMEZ",
            title = " Yeni Unvan ",
            taxNumber = "98765432109",
            phone = "05551112233",
            email = "yeni@ornek.com",
            address = "Yeni Adres 5",
            city = "İzmir",
            priceListId,
            salesRepUserId = repId,
            isActive = false,
            rowVersion = Convert.ToBase64String(created.RowVersion),
        });

        response.StatusCode.Should().Be(HttpStatusCode.OK);
        var dto = (await response.Content.ReadFromJsonAsync<CustomerDto>())!;
        dto.Code.Should().Be(created.Code);
        dto.Title.Should().Be("Yeni Unvan");
        dto.IsActive.Should().BeFalse();
        dto.SalesRepName.Should().NotBeNullOrEmpty();
        dto.RowVersion.Should().NotBeEquivalentTo(created.RowVersion);

        await using var scope = factory.Services.CreateAsyncScope();
        var audit = await scope.ServiceProvider.GetRequiredService<AppDbContext>().AuditLogs
            .SingleAsync(a => a.Action == CustomerService.UpdatedAction && a.EntityId == created.Id.ToString(CultureInfo.InvariantCulture));
        audit.OldValues.Should().NotBeNull();
        audit.NewValues.Should().NotBeNull().And.NotContain("98765432109").And.NotContain("05551112233")
            .And.NotContain("yeni@ornek.com").And.NotContain("Yeni Adres");
    }

    [Fact]
    public async Task Stale_row_version_returns_409_even_when_nothing_changed()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var created = await CreateAsync(admin, NewCode(), "Çakışma");
        var version = Convert.ToBase64String(created.RowVersion);

        (await admin.PutAsJsonAsync($"{Path}/{created.Id}", UpdateBody("Birinci", version))).StatusCode.Should().Be(HttpStatusCode.OK);
        var stale = await admin.PutAsJsonAsync($"{Path}/{created.Id}", UpdateBody("İkinci", version));
        var staleSame = await admin.PutAsJsonAsync($"{Path}/{created.Id}", UpdateBody("Birinci", version));

        stale.StatusCode.Should().Be(HttpStatusCode.Conflict);
        staleSame.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await admin.GetFromJsonAsync<CustomerDto>($"{Path}/{created.Id}"))!.Title.Should().Be("Birinci");
    }

    [Fact]
    public async Task Update_with_invalid_input_returns_400_and_unknown_id_404()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var created = await CreateAsync(admin, NewCode(), "Doğrulama");
        var version = Convert.ToBase64String(created.RowVersion);

        var noVersion = await admin.PutAsJsonAsync($"{Path}/{created.Id}", new { title = "X", isActive = true });
        var noTitle = await admin.PutAsJsonAsync($"{Path}/{created.Id}", UpdateBody("", version));
        var badList = await admin.PutAsJsonAsync($"{Path}/{created.Id}", UpdateBody("X", version, priceListId: 999_999));
        var unknown = await admin.PutAsJsonAsync($"{Path}/999999", UpdateBody("X", StaleVersion));

        (await noVersion.Content.ReadFromJsonAsync<HttpValidationProblemDetails>())!.Errors.Should().ContainKey("RowVersion");
        noVersion.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        noTitle.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        badList.StatusCode.Should().Be(HttpStatusCode.BadRequest);
        await ShouldBeNotFoundAsync(unknown);
    }

    // ---------- Silme ----------

    [Fact]
    public async Task Delete_is_soft_hides_customer_and_same_code_restores_it()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var code = NewCode();
        var created = await CreateAsync(admin, code, "Silinecek");

        (await admin.DeleteAsync($"{Path}/{created.Id}")).StatusCode.Should().Be(HttpStatusCode.NoContent);

        await ShouldBeNotFoundAsync(await admin.GetAsync($"{Path}/{created.Id}"));
        await ShouldBeNotFoundAsync(await admin.DeleteAsync($"{Path}/{created.Id}"));
        (await admin.GetFromJsonAsync<PagedResult<CustomerListItemDto>>($"{Path}?pageSize=100&q={code}"))!.Items.Should().BeEmpty();
        await using (var scope = factory.Services.CreateAsyncScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            (await db.Customers.IgnoreQueryFilters().SingleAsync(c => c.Id == created.Id)).IsDeleted.Should().BeTrue();
            (await db.AuditLogs.AnyAsync(a => a.Action == CustomerService.DeletedAction && a.EntityId == created.Id.ToString(CultureInfo.InvariantCulture)))
                .Should().BeTrue();
        }

        var restored = await admin.PostAsJsonAsync(Path, new CustomerInput(code, "Geri Gelen"));

        restored.StatusCode.Should().Be(HttpStatusCode.Created);
        (await restored.Content.ReadFromJsonAsync<CustomerDto>())!.Id.Should().Be(created.Id);
        (await admin.GetFromJsonAsync<CustomerDto>($"{Path}/{created.Id}"))!.Title.Should().Be("Geri Gelen");
    }

    [Fact]
    public async Task Delete_with_active_dealer_user_returns_409_until_user_is_deactivated()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customer = await CreateAsync(admin, NewCode(), "Bayili Müşteri");
        var userResponse = await admin.PostAsJsonAsync(UsersPath, new
        {
            email = $"bayi-{Guid.NewGuid():N}@katalog.local",
            password = TestAuth.NewPassword(),
            fullName = "Bağlı Bayi",
            role = "Dealer",
            customerId = customer.Id,
        });
        userResponse.StatusCode.Should().Be(HttpStatusCode.Created);
        var user = (await userResponse.Content.ReadFromJsonAsync<UserDto>())!;

        var blocked = await admin.DeleteAsync($"{Path}/{customer.Id}");

        blocked.StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await blocked.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be(CustomerService.ActiveDealerUserMessage);
        (await admin.GetAsync($"{Path}/{customer.Id}")).StatusCode.Should().Be(HttpStatusCode.OK);

        (await admin.PutAsJsonAsync($"{UsersPath}/{user.Id}",
            new { fullName = user.FullName, role = "Dealer", customerId = customer.Id, isActive = false, rowVersion = user.RowVersion }))
            .StatusCode.Should().Be(HttpStatusCode.OK);
        (await admin.DeleteAsync($"{Path}/{customer.Id}")).StatusCode.Should().Be(HttpStatusCode.NoContent);
    }

    // ---------- Kullanıcı listesi filtresi ----------

    [Fact]
    public async Task Users_list_filters_by_role_and_is_active()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var passiveRep = await factory.CreateUserAsync(TestAuth.NewPassword(), UserRole.SalesRep, isActive: false);

        var reps = (await admin.GetFromJsonAsync<PagedResult<UserDto>>($"{UsersPath}?pageSize=100&role=SalesRep"))!;
        var activeReps = (await admin.GetFromJsonAsync<PagedResult<UserDto>>($"{UsersPath}?pageSize=100&role=salesrep&isActive=true"))!;

        reps.Items.Should().NotBeEmpty().And.OnlyContain(u => u.Role == "SalesRep").And.Contain(u => u.Id == passiveRep.Id);
        activeReps.Items.Should().OnlyContain(u => u.Role == "SalesRep" && u.IsActive).And.NotContain(u => u.Id == passiveRep.Id);
    }

    [Theory]
    [InlineData("Bilinmeyen")]
    [InlineData("1")]
    [InlineData("99")]
    public async Task Users_list_with_invalid_role_returns_400(string role)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);

        (await admin.GetAsync($"{UsersPath}?role={role}")).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    [Fact]
    public async Task Users_list_role_filter_stays_admin_only()
    {
        using var staff = await factory.CreateClientAsAsync(UserRole.Staff);

        (await staff.GetAsync($"{UsersPath}?role=SalesRep")).StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    // ---------- Yardımcılar ----------

    private static string NewCode() => "T" + Guid.NewGuid().ToString("N")[..10].ToUpperInvariant();

    private static object UpdateBody(string title, string rowVersion, int? priceListId = null, int? salesRepUserId = null) =>
        new { title, isActive = true, priceListId, salesRepUserId, rowVersion };

    private static async Task<CustomerDto> CreateAsync(
        HttpClient admin, string code, string title, int? salesRepUserId = null, string? city = null, string? taxNumber = null,
        string? phone = null, string? email = null, string? address = null, bool isActive = true)
    {
        var response = await admin.PostAsJsonAsync(Path, new CustomerInput(
            code, title, taxNumber, null, phone, email, address, city, null, salesRepUserId, isActive));
        response.StatusCode.Should().Be(HttpStatusCode.Created);
        return (await response.Content.ReadFromJsonAsync<CustomerDto>())!;
    }

    private static async Task ShouldBeNotFoundAsync(HttpResponseMessage response)
    {
        response.StatusCode.Should().Be(HttpStatusCode.NotFound);
        (await response.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be(CustomerService.NotFoundMessage);
    }

    private async Task<int> CustomerIdAsync(string code)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await scope.ServiceProvider.GetRequiredService<AppDbContext>().Customers
            .Where(c => c.Code == code).Select(c => c.Id).SingleAsync();
    }

    private async Task<int> PriceListIdAsync()
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await scope.ServiceProvider.GetRequiredService<AppDbContext>().PriceLists.Select(p => p.Id).FirstAsync();
    }

    private async Task<int> CountVisibleAsync()
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await scope.ServiceProvider.GetRequiredService<AppDbContext>().Customers.CountAsync();
    }

    private async Task<int[]> AssignedIdsAsync(int repId)
    {
        await using var scope = factory.Services.CreateAsyncScope();
        return await scope.ServiceProvider.GetRequiredService<AppDbContext>().Customers
            .Where(c => c.SalesRepUserId == repId).Select(c => c.Id).ToArrayAsync();
    }

    private async Task<int> SeedUserIdAsync(UserRole role)
    {
        var email = TestAuth.SeedEmail(role);
        await using var scope = factory.Services.CreateAsyncScope();
        return await scope.ServiceProvider.GetRequiredService<AppDbContext>().Users
            .Where(u => u.Email == email).Select(u => u.Id).SingleAsync();
    }
}
