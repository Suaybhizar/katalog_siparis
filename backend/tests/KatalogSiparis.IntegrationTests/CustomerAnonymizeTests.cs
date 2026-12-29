using System.Globalization;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Customers;
using KatalogSiparis.Application.Users;
using KatalogSiparis.Domain.Enums;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;

namespace KatalogSiparis.IntegrationTests;

/// <summary>KVKK: silinmiş müşterinin kişisel verisi kalıcı kalkar, siparişleri kalır (D-053).</summary>
[Collection(ApiTestGroup.Name)]
public sealed class CustomerAnonymizeTests(ApiFactory factory)
{
    private const string Path = "/api/v1/customers";
    private const string DeletedPath = Path + "/deleted";
    private static readonly byte[] AnyVersion = [0, 0, 0, 0, 0, 0, 0, 1];

    // Veritabanının her yerinde aranabilsin diye değerlerin hepsi benzersiz.
    private readonly string _marker = "Gizli" + Guid.NewGuid().ToString("N")[..12];
    private readonly string _taxNumber = Random.Shared.NextInt64(1_000_000_000, 9_999_999_999).ToString(CultureInfo.InvariantCulture);
    private readonly string _phone = "0" + Random.Shared.NextInt64(5_000_000_000, 5_999_999_999).ToString(CultureInfo.InvariantCulture);

    [Fact]
    public async Task Without_token_returns_401()
    {
        using var client = factory.CreateClient();

        (await client.GetAsync(DeletedPath)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
        (await PostAsync(client, 1, AnyVersion)).StatusCode.Should().Be(HttpStatusCode.Unauthorized);
    }

    [Theory]
    [InlineData(UserRole.Staff)]
    [InlineData(UserRole.SalesRep)]
    [InlineData(UserRole.Dealer)]
    public async Task Other_roles_get_403(UserRole role)
    {
        using var client = await factory.CreateClientAsAsync(role);

        (await client.GetAsync(DeletedPath)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
        (await PostAsync(client, 1, AnyVersion)).StatusCode.Should().Be(HttpStatusCode.Forbidden);
    }

    [Fact]
    public async Task No_table_keeps_the_personal_data_and_the_order_stays()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customer = await CreateAsync(admin);
        var (userId, orderId) = await AddDealerWithOrderAsync(admin, customer.Id);
        var before = await OrderAsync(admin, orderId);
        (await FindAsync(_marker, _taxNumber, _phone)).Should().NotBeEmpty("arama gerçekten bulabilmeli");
        await DeleteAsync(admin, customer.Id);

        var deleted = await DeletedAsync(admin, customer.Code);
        deleted.DeletedAt!.Value.Kind.Should().Be(DateTimeKind.Utc);
        (await PostAsync(admin, customer.Id, deleted.RowVersion)).StatusCode.Should().Be(HttpStatusCode.NoContent);

        (await FindAsync(_marker, _taxNumber, _phone, customer.Code)).Should().BeEmpty();
        var after = await OrderAsync(admin, orderId);
        after.GetProperty("grandTotal").GetString().Should().Be(before.GetProperty("grandTotal").GetString());
        after.GetProperty("customerTitle").GetString().Should().Be(CustomerAnonymizer.AnonymousTitle(customer.Id));
        (await admin.GetFromJsonAsync<UserDto>($"/api/v1/users/{userId}"))!.IsActive.Should().BeFalse();
        (await DeletedAsync(admin, CustomerAnonymizer.AnonymousCode(customer.Id))).AnonymizedAt.Should().NotBeNull();
    }

    [Fact]
    public async Task Same_code_opens_a_new_customer_and_the_anonymous_record_cannot_come_back()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customer = await CreateAsync(admin);
        await DeleteAsync(admin, customer.Id);
        var version = (await DeletedAsync(admin, customer.Code)).RowVersion;
        (await PostAsync(admin, customer.Id, version)).EnsureSuccessStatusCode();

        var again = await admin.PostAsJsonAsync(Path, new CustomerInput(customer.Code, "Yeni müşteri"));
        var restore = await admin.PostAsJsonAsync(Path, new CustomerInput(CustomerAnonymizer.AnonymousCode(customer.Id), "X"));

        (await again.Content.ReadFromJsonAsync<CustomerDto>())!.Id.Should().NotBe(customer.Id);
        restore.StatusCode.Should().Be(HttpStatusCode.Conflict);
    }

    [Fact]
    public async Task Active_stale_repeated_and_unknown_customers_are_rejected()
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        var customer = await CreateAsync(admin);

        await ShouldFailAsync(await PostAsync(admin, customer.Id, customer.RowVersion), HttpStatusCode.Conflict, CustomerAnonymizer.NotDeletedMessage);
        await DeleteAsync(admin, customer.Id);
        (await PostAsync(admin, customer.Id, AnyVersion)).StatusCode.Should().Be(HttpStatusCode.Conflict);
        (await PostAsync(admin, customer.Id, [])).StatusCode.Should().Be(HttpStatusCode.BadRequest);
        (await PostAsync(admin, int.MaxValue, AnyVersion)).StatusCode.Should().Be(HttpStatusCode.NotFound);

        var version = (await DeletedAsync(admin, customer.Code)).RowVersion;
        (await PostAsync(admin, customer.Id, version)).StatusCode.Should().Be(HttpStatusCode.NoContent);
        await ShouldFailAsync(await PostAsync(admin, customer.Id, version), HttpStatusCode.Conflict, CustomerAnonymizer.AlreadyAnonymizedMessage);
    }

    [Theory]
    [InlineData("?page=0")]
    [InlineData("?pageSize=101")]
    public async Task Invalid_paging_returns_400(string query)
    {
        using var admin = await factory.CreateClientAsAsync(UserRole.Admin);
        (await admin.GetAsync(DeletedPath + query)).StatusCode.Should().Be(HttpStatusCode.BadRequest);
    }

    private static Task<HttpResponseMessage> PostAsync(HttpClient client, int id, byte[] rowVersion) =>
        client.PostAsJsonAsync($"{Path}/{id}/anonymize", new AnonymizeCustomerInput(rowVersion));

    private static async Task ShouldFailAsync(HttpResponseMessage response, HttpStatusCode status, string message)
    {
        response.StatusCode.Should().Be(status);
        (await response.Content.ReadFromJsonAsync<ProblemDetails>())!.Title.Should().Be(message);
    }

    private async Task<CustomerDto> CreateAsync(HttpClient admin)
    {
        var response = await admin.PostAsJsonAsync(Path, new CustomerInput(
            "T" + Guid.NewGuid().ToString("N")[..10].ToUpperInvariant(), $"{_marker} Ticaret", _taxNumber, $"{_marker} VD",
            _phone, $"{_marker}@ornek.test", $"{_marker} Sokak", _marker));
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<CustomerDto>())!;
    }

    private static async Task DeleteAsync(HttpClient admin, int id) =>
        (await admin.DeleteAsync($"{Path}/{id}")).StatusCode.Should().Be(HttpStatusCode.NoContent);

    private static async Task<DeletedCustomerDto> DeletedAsync(HttpClient admin, string code) =>
        (await admin.GetFromJsonAsync<PagedResult<DeletedCustomerDto>>($"{DeletedPath}?q={code}"))!.Items.Single();

    private static async Task<JsonElement> OrderAsync(HttpClient client, int id) =>
        await client.GetFromJsonAsync<JsonElement>($"/api/v1/orders/{id}");

    /// <summary>Bayi ekler, onunla sipariş verir, sonra bayiyi pasif yapar.</summary>
    private async Task<(int UserId, int OrderId)> AddDealerWithOrderAsync(HttpClient admin, int customerId)
    {
        var password = TestAuth.NewPassword();
        var email = $"{_marker}@bayi.test";
        var created = await admin.PostAsJsonAsync("/api/v1/users",
            new { email, password, fullName = $"{_marker} Bayi", role = "Dealer", customerId });
        created.EnsureSuccessStatusCode();
        var user = (await created.Content.ReadFromJsonAsync<UserDto>())!;

        using var dealer = factory.CreateClient();
        dealer.DefaultRequestHeaders.Authorization =
            new AuthenticationHeaderValue("Bearer", (await dealer.LoginAsync(email, password)).AccessToken);
        var products = await dealer.GetFromJsonAsync<JsonElement>("/api/v1/products?pageSize=1");
        var barcode = products.GetProperty("items")[0].GetProperty("barcode").GetString();
        var order = await dealer.PostAsJsonAsync("/api/v1/orders",
            new { customerId, idempotencyKey = Guid.NewGuid().ToString(), items = new[] { new { barcode, quantity = 2 } } });
        order.EnsureSuccessStatusCode();
        var orderId = (await order.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetInt32();

        (await admin.PutAsJsonAsync($"/api/v1/users/{user.Id}",
            new { fullName = user.FullName, role = "Dealer", customerId, isActive = false, rowVersion = user.RowVersion })).EnsureSuccessStatusCode();
        return (user.Id, orderId);
    }

    /// <summary>Bütün tabloların bütün metin sütunlarında arar; sonradan eklenen sütun da kapsanır.</summary>
    private static async Task<List<string>> FindAsync(params string[] values)
    {
        await using var connection = new SqlConnection(ApiFactory.ConnectionString);
        await connection.OpenAsync();
        var columns = new List<(string Table, string Column)>();
        await using (var list = new SqlCommand(
            "SELECT TABLE_NAME, COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE DATA_TYPE IN ('nvarchar','varchar','nchar','char')", connection))
        await using (var reader = await list.ExecuteReaderAsync())
        {
            while (await reader.ReadAsync())
            {
                columns.Add((reader.GetString(0), reader.GetString(1)));
            }
        }

        var found = new List<string>();
        foreach (var (table, column) in columns)
        {
            foreach (var value in values)
            {
                await using var search = new SqlCommand(
                    $"SELECT COUNT(*) FROM [{table}] WHERE [{column}] LIKE '%' + @value + '%'", connection);
                search.Parameters.AddWithValue("@value", value);
                if ((int)(await search.ExecuteScalarAsync())! > 0)
                {
                    found.Add($"{table}.{column}: {value}");
                }
            }
        }
        return found;
    }
}
