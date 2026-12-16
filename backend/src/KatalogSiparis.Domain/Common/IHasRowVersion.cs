namespace KatalogSiparis.Domain.Common;

/// <summary>İyimser eşzamanlılık: iki kişi aynı kaydı düzenlerse ikincisi çakışma hatası alır.</summary>
public interface IHasRowVersion
{
    byte[] RowVersion { get; set; }
}
