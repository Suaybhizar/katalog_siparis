using FluentValidation;
using FluentValidation.Results;

namespace KatalogSiparis.Application.Common.Paging;

/// <summary>Sayfalı liste yanıtı (?page=1&amp;pageSize=20).</summary>
public sealed record PagedResult<T>(IReadOnlyList<T> Items, int Page, int PageSize, int TotalCount);

public static class Paging
{
    public const int DefaultPageSize = 20;

    /// <summary>Güvenlik: tek istekte en fazla bu kadar kayıt (CLAUDE.md §8).</summary>
    public const int MaxPageSize = 100;

    /// <summary>Atlanacak kayıt sayısı (sayfa x boyut) <c>int</c> sınırını aşmasın.</summary>
    public const int MaxPage = 1_000_000;

    public static readonly string MaxPageMessage = $"Sayfa numarası en fazla {MaxPage} olabilir.";

    public static void Validate(int page, int pageSize)
    {
        var errors = new List<ValidationFailure>();
        if (page < 1)
        {
            errors.Add(new ValidationFailure("page", "Sayfa numarası 1 veya daha büyük olmalıdır."));
        }
        if (page > MaxPage)
        {
            errors.Add(new ValidationFailure("page", MaxPageMessage));
        }
        if (pageSize is < 1 or > MaxPageSize)
        {
            errors.Add(new ValidationFailure("pageSize", $"Sayfa boyutu 1 ile {MaxPageSize} arasında olmalıdır."));
        }
        if (errors.Count > 0)
        {
            throw new ValidationException(errors);
        }
    }
}
