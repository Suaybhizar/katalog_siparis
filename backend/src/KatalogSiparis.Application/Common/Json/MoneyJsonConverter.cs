using System.Globalization;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace KatalogSiparis.Application.Common.Json;

/// <summary>
/// Para JSON'da metin olarak gider: "89.90" (nokta ondalık, her zaman 2 hane). İstemci double'a çevirmeden
/// kuruşa dönüştürebilsin diye (D-030). Okurken metin veya sayı kabul edilir.
/// </summary>
public sealed class MoneyJsonConverter : JsonConverter<decimal>
{
    public override decimal Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) =>
        reader.TokenType switch
        {
            JsonTokenType.Number => reader.GetDecimal(),
            JsonTokenType.String when decimal.TryParse(reader.GetString(), NumberStyles.AllowLeadingSign | NumberStyles.AllowDecimalPoint, CultureInfo.InvariantCulture, out var value) => value,
            _ => throw new JsonException("Tutar geçersiz."),
        };

    public override void Write(Utf8JsonWriter writer, decimal value, JsonSerializerOptions options) =>
        writer.WriteStringValue(Math.Round(value, 2, MidpointRounding.AwayFromZero).ToString("0.00", CultureInfo.InvariantCulture));
}

/// <summary><see cref="MoneyJsonConverter"/>'ın boş olabilen tutarlar için hali.</summary>
public sealed class NullableMoneyJsonConverter : JsonConverter<decimal?>
{
    private static readonly MoneyJsonConverter Inner = new();

    public override bool HandleNull => false;

    public override decimal? Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) =>
        Inner.Read(ref reader, typeof(decimal), options);

    public override void Write(Utf8JsonWriter writer, decimal? value, JsonSerializerOptions options) =>
        Inner.Write(writer, value!.Value, options);
}
