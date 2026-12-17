using KatalogSiparis.Api.Auth;
using KatalogSiparis.Application.Common.Paging;
using KatalogSiparis.Application.Users;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace KatalogSiparis.Api.Controllers;

/// <summary>Kullanıcı yönetimi, yalnızca admin. Yönetim ekranı Faz 6'da; o zamana kadar Swagger'dan kullanılır (D-027).</summary>
[Authorize(Policy = Policies.AdminOnly)]
public sealed class UsersController(UserService users) : ApiControllerBase
{
    [HttpGet]
    [ProducesResponseType<PagedResult<UserDto>>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    public Task<PagedResult<UserDto>> List(
        int page = 1, int pageSize = Paging.DefaultPageSize, string? role = null, bool? isActive = null,
        CancellationToken cancellationToken = default) =>
        users.ListAsync(page, pageSize, role, isActive, cancellationToken);

    [HttpGet("{id:int}")]
    [ProducesResponseType<UserDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public Task<UserDto> Get(int id, CancellationToken cancellationToken) =>
        users.GetAsync(id, cancellationToken);

    /// <summary>Kullanıcı ekler. Bayi rolünde customerId zorunlu, diğer rollerde boş olmalı.</summary>
    [HttpPost]
    [ProducesResponseType<UserDto>(StatusCodes.Status201Created)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public async Task<ActionResult<UserDto>> Create(CreateUserInput input, CancellationToken cancellationToken)
    {
        var user = await users.CreateAsync(input, cancellationToken);
        return CreatedAtAction(nameof(Get), new { id = user.Id }, user);
    }

    /// <summary>Ad, rol, müşteri ve aktiflik. rowVersion son okunan değer olmalı; arada değiştiyse 409.</summary>
    [HttpPut("{id:int}")]
    [ProducesResponseType<UserDto>(StatusCodes.Status200OK)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict)]
    public Task<UserDto> Update(int id, UpdateUserInput input, CancellationToken cancellationToken) =>
        users.UpdateAsync(id, input, cancellationToken);

    /// <summary>Yeni şifre verir, hesap kilidini açar, kullanıcının açık oturumlarını kapatır.</summary>
    [HttpPost("{id:int}/password")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ValidationProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound)]
    public async Task<IActionResult> ResetPassword(int id, ResetPasswordInput input, CancellationToken cancellationToken)
    {
        await users.ResetPasswordAsync(id, input, cancellationToken);
        return NoContent();
    }
}
